import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/src/screens/manage/listing_controller.dart';
import 'package:ui/testing/text_fits.dart';

import '../contract/support.dart';
import 'support.dart';

const _pending = 'Waiting for approval';
const _approved = 'Approved';

class _Clock {
  var now = DateTime.utc(2026, 12, 17, 10);

  DateTime read() => now;
}

Map<String, Object?> _request(int id, {int status = 1, int tmdbId = 19}) {
  final wire = results('requests').first;
  return {
    ...wire,
    'id': id,
    'status': status,
    'is4k': false,
    'media': {
      ...wire['media']! as Map<String, Object?>,
      'tmdbId': tmdbId,
      'mediaType': 'movie',
    },
    'requestedBy': {'id': 2, 'displayName': 'User 2'},
  };
}

Answer _page(List<Object?> results, {int pages = 1}) => json({
  'pageInfo': {'pages': pages, 'pageSize': 20, 'results': results.length},
  'results': results,
});

Map<String, Object?> _movie(int id, String title) => {
  'id': id,
  'title': title,
  'releaseDate': '1927-02-06',
  'mediaInfo': {'id': 4, 'status': 2, 'status4k': 1, 'requests': <Object?>[]},
};

Map<String, Object?> _issue({int status = 1}) => {
  ...recorded('issue'),
  'status': status,
  'media': {'mediaType': 'movie', 'tmdbId': 19},
  'createdBy': {'id': 2, 'displayName': 'User 2'},
};

HeldServer _server({List<Object?>? requests, Map<String, Object?>? issue}) =>
    HeldServer()
      ..set(
        'GET api/v1/auth/me',
        json({
          ...recorded('auth_me_admin'),
          'id': 1,
          'permissions': Bits.admin,
        }),
      )
      ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
      ..set('GET api/v1/request', _page(requests ?? [_request(10)]))
      ..set('GET api/v1/movie/19', json(_movie(19, 'Metropolis')))
      ..set('GET api/v1/movie/20', json(_movie(20, 'Nosferatu')))
      ..set('GET api/v1/issue', _page([issue ?? _issue()]))
      ..set('POST api/v1/request/10/approve', ok(fixture('approve')));

Finder _button(String label) => find.widgetWithText(TextButton, label);

int _reads(FakeSeerr server) => server.reads('request').length;

Future<void> _wait(WidgetTester tester, _Clock clock, int seconds) async {
  clock.now = clock.now.add(Duration(seconds: seconds));
  await tester.pump(Duration(seconds: seconds));
  await tester.pump();
  await tester.pump();
}

Future<_Clock> _open(
  WidgetTester tester,
  FakeSeerr server, {
  String at = 'seerr/requests',
  Size size = const Size(400, 2000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
}) async {
  final clock = _Clock();
  await openSeerr(
    tester,
    server,
    at: at,
    size: size,
    textScale: textScale,
    brightness: brightness,
    trueBlack: trueBlack,
    overrides: [listClockProvider.overrideWithValue(clock.read)],
  );
  return clock;
}

void main() {
  group('the Requests list reads again while shown', () {
    testWidgets('every 30 seconds, one session read and the page', (
      tester,
    ) async {
      final server = _server();
      final clock = await _open(tester, server);
      final first = _reads(server);

      await _wait(tester, clock, 29);
      expect(_reads(server), first);
      await _wait(tester, clock, 1);
      expect(_reads(server), first + 1);
      await _wait(tester, clock, 30);
      expect(_reads(server), first + 2);
      expect(server.reads('auth/me').length, first + 2);
    });

    testWidgets('a request that changed state changes its chip and buttons', (
      tester,
    ) async {
      final server = _server();
      final clock = await _open(tester, server);
      expect(inList(_pending), findsOneWidget);
      expect(_button('Approve'), findsOneWidget);
      expect(_button('Decline'), findsOneWidget);

      server.set('GET api/v1/request', _page([_request(10, status: 2)]));
      await _wait(tester, clock, 30);

      expect(inList(_pending), findsNothing);
      expect(inList(_approved), findsOneWidget);
      expect(_button('Approve'), findsNothing);
      expect(_button('Decline'), findsNothing);
    });

    testWidgets('a request that is gone from the server leaves the list', (
      tester,
    ) async {
      final server = _server(
        requests: [_request(10), _request(11, tmdbId: 20)],
      );
      final clock = await _open(tester, server);
      expect(find.text('Nosferatu'), findsOneWidget);

      server.set('GET api/v1/request', _page([_request(10)]));
      await _wait(tester, clock, 30);

      expect(find.text('Nosferatu'), findsNothing);
      expect(find.text('Metropolis'), findsOneWidget);
    });

    testWidgets('reads only the pages that are loaded, one at a time', (
      tester,
    ) async {
      final server = _server()
        ..set('GET api/v1/request', _page([_request(10)], pages: 3));
      final clock = await _open(tester, server);
      server.set(
        'GET api/v1/request',
        _page([_request(9, tmdbId: 20)], pages: 3),
      );
      await tester.tap(find.text('Show more'));
      await tester.pump();
      await tester.pump();
      final before = server.reads('request').length;

      await _wait(tester, clock, 30);

      final read = server.reads('request').skip(before).toList();
      expect(
        [for (final request in read) request.query['skip']?.single],
        ['0', '20'],
      );
    });

    testWidgets('keeps the place in the list', (tester) async {
      final server = _server(
        requests: [for (var id = 20; id > 10; id--) _request(id)],
      );
      final clock = await _open(tester, server, size: const Size(400, 500));
      final list = find.byType(Scrollable).last;
      await tester.drag(list, const Offset(0, -700));
      await tester.pump();
      final at = tester.state<ScrollableState>(list).position.pixels;
      expect(at, greaterThan(0));

      await _wait(tester, clock, 30);

      expect(tester.state<ScrollableState>(list).position.pixels, at);
    });

    testWidgets('reads nothing while another screen covers it', (tester) async {
      final server = _server();
      final clock = await _open(tester, server);
      final router = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(
        router.push(
          MaterialPageRoute<void>(builder: (_) => const Text('over')),
        ),
      );
      await tester.pumpAndSettle();
      final sent = server.requests.length;

      await _wait(tester, clock, 300);
      expect(server.requests.length, sent);

      router.pop();
      await tester.pumpAndSettle();
      await _wait(tester, clock, 1);
      expect(server.requests.length, greaterThan(sent));
    });

    testWidgets('reads nothing in the background and reads on return', (
      tester,
    ) async {
      final server = _server();
      final clock = await _open(tester, server);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      final sent = server.requests.length;

      await _wait(tester, clock, 300);
      expect(server.requests.length, sent);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _wait(tester, clock, 1);
      expect(server.requests.length, greaterThan(sent));
    });

    testWidgets('reads nothing while it is being asked, then goes on', (
      tester,
    ) async {
      final server = _server();
      final clock = await _open(tester, server);
      await tester.tap(_button('Approve'));
      await tester.pumpAndSettle();
      final sent = server.requests.length;

      await _wait(tester, clock, 300);
      expect(server.requests.length, sent);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await _wait(tester, clock, 30);
      expect(server.requests.length, greaterThan(sent));
    });

    testWidgets('reads nothing while its own change is on its way', (
      tester,
    ) async {
      final server = _server()
        ..held['POST api/v1/request/10/approve'] = Completer<void>();
      final clock = await _open(tester, server);
      await tester.tap(_button('Approve'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Approve and send'));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      final sent = server.requests.length;

      await _wait(tester, clock, 300);
      expect(server.requests.length, sent);
      expect(server.writes.length, 1);

      server.set('GET api/v1/request', _page([_request(10, status: 2)]));
      server.held['POST api/v1/request/10/approve']!.complete();
      await tester.pumpAndSettle();
      expect(inList(_approved), findsOneWidget);
      expect(inList(_pending), findsNothing);
    });

    testWidgets('a stale Approve is refused out loud and sends nothing', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server);
      expect(inList(_pending), findsOneWidget);
      await tester.tap(_button('Approve'));
      await tester.pumpAndSettle();
      server.set('GET api/v1/request', _page([_request(10, status: 2)]));

      await tester.tap(find.widgetWithText(FilledButton, 'Approve and send'));
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
      expect(
        find.textContaining('Metropolis is no longer waiting for approval.'),
        findsOneWidget,
      );
      expect(inList(_pending), findsNothing);
      expect(inList(_approved), findsOneWidget);
    });

    testWidgets('a failed read keeps the list, says so, and waits longer', (
      tester,
    ) async {
      final server = _server();
      final clock = await _open(tester, server);
      final first = _reads(server);

      server.set('GET api/v1/request', answered(403, '{"message":"no"}'));
      await _wait(tester, clock, 30);
      expect(_reads(server), first + 1);
      expect(find.text('Metropolis'), findsOneWidget);
      expect(find.textContaining('Saved data from'), findsOneWidget);
      expect(_button('Approve').evaluate().isNotEmpty, isTrue);
      expect(tester.widget<TextButton>(_button('Approve')).onPressed, isNull);

      await _wait(tester, clock, 30);
      expect(_reads(server), first + 1);
      await _wait(tester, clock, 30);
      expect(_reads(server), first + 2);
      await _wait(tester, clock, 119);
      expect(_reads(server), first + 2);
      await _wait(tester, clock, 1);
      expect(_reads(server), first + 3);

      server.set('GET api/v1/request', _page([_request(10, status: 2)]));
      await _wait(tester, clock, 240);
      expect(find.textContaining('Saved data from'), findsNothing);
      expect(inList(_approved), findsOneWidget);
      final good = _reads(server);
      await _wait(tester, clock, 30);
      expect(_reads(server), good + 1);
    });

    for (final (age, said) in [
      (const Duration(seconds: 59), null),
      (const Duration(seconds: 60), 'Read 1 minute ago'),
      (const Duration(minutes: 5), 'Read 5 minutes ago'),
      (const Duration(hours: 3), 'Read 3 hours ago'),
      (const Duration(days: 2), 'Read 2 days ago'),
    ]) {
      testWidgets('the age line of ${age.inSeconds} seconds: $said', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final server = _server();
        final clock = await _open(tester, server);
        expect(find.textContaining('Read '), findsNothing);

        clock.now = clock.now.add(age);
        await tester.pump(const Duration(seconds: 15));

        if (said == null) {
          expect(find.textContaining('Read '), findsNothing);
        } else {
          expect(find.text(said), findsOneWidget);
          final line = tester.getSemantics(find.text(said));
          expect(line.label, said);
          expect(line.flagsCollection.isLiveRegion, isFalse);
          await _wait(tester, clock, 15);
          expect(find.textContaining('Read '), findsNothing);
        }
        semantics.dispose();
      });
    }
  });

  group('the Issues list reads again while shown', () {
    testWidgets('an issue that was resolved changes its word', (tester) async {
      final server = _server();
      final clock = await _open(tester, server, at: 'seerr/issues');
      final first = server.reads('issue').length;
      expect(find.text('Open'), findsWidgets);

      server.set('GET api/v1/issue', _page([_issue(status: 2)]));
      await _wait(tester, clock, 30);

      expect(server.reads('issue').length, greaterThan(first));
      expect(
        find.descendant(
          of: find.byType(ListView),
          matching: find.text('Resolved'),
        ),
        findsWidgets,
      );
    });

    testWidgets('reads nothing while another screen covers it', (tester) async {
      final server = _server();
      final clock = await _open(tester, server, at: 'seerr/issues');
      final router = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(
        router.push(
          MaterialPageRoute<void>(builder: (_) => const Text('over')),
        ),
      );
      await tester.pumpAndSettle();
      final sent = server.requests.length;

      await _wait(tester, clock, 300);

      expect(server.requests.length, sent);
    });
  });

  for (final (brightness, trueBlack) in [
    (Brightness.light, false),
    (Brightness.dark, false),
    (Brightness.dark, true),
  ]) {
    for (var step = 4; step <= 12; step++) {
      final scale = step / 4;
      testWidgets('the age line fits at 320 dp and $scale times text, '
          '$brightness${trueBlack ? ' true black' : ''}', (tester) async {
        final server = _server();
        final clock = await _open(
          tester,
          server,
          size: const Size(320, 640),
          textScale: scale,
          brightness: brightness,
          trueBlack: trueBlack,
        );
        clock.now = clock.now.add(const Duration(minutes: 125));
        await tester.pump(const Duration(seconds: 15));

        final line = find.text('Read 2 hours ago');
        expect(line, findsOneWidget);
        expect(
          find.descendant(
            of: find.ancestor(of: line, matching: find.byType(Row)).first,
            matching: find.byIcon(Icons.schedule),
          ),
          findsOneWidget,
        );
        expectTextFits(
          find.descendant(of: line, matching: find.byType(RichText)),
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
