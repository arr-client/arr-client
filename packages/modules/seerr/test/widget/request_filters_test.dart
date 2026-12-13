import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';

import '../contract/support.dart';
import 'support.dart';

class _Server extends FakeSeerr {
  _Server({this.me, this.refusesType = false});

  final Answer? me;

  final bool refusesType;

  @override
  Answer decide(ServiceRequest request) {
    if (refusesType &&
        request.path == 'api/v1/request' &&
        request.query.containsKey('mediaType')) {
      return answered(400, '');
    }
    if (request.method == HttpMethod.get &&
        request.path == 'api/v1/request' &&
        on['GET api/v1/request'] == null) {
      return switch (request.query['filter']?.single) {
        'failed' => ok(fixture('requests_failed')),
        'pending' => ok(fixture('requests_member_pending')),
        'available' || 'completed' => ok(fixture('requests_member_completed')),
        _ => ok(fixture('requests')),
      };
    }
    if (request.method == HttpMethod.get &&
        request.path == 'api/v1/auth/me' &&
        me != null &&
        on['GET api/v1/auth/me'] == null) {
      return me!;
    }
    return super.decide(request);
  }

  Map<String, List<String>> get lastAsked => reads('request').last.query;
}

Answer _memberWith(int bits) =>
    json({...recorded('auth_me_member'), 'permissions': bits});

Finder _chip(String label) => find.widgetWithText(ChoiceChip, label);

bool _selected(WidgetTester tester, String label) =>
    tester.widget<ChoiceChip>(_chip(label)).selected;

Future<void> _open(
  WidgetTester tester,
  FakeSeerr server, {
  Size size = const Size(400, 2000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
}) => openSeerr(
  tester,
  server,
  at: 'seerr/requests',
  size: size,
  textScale: textScale,
  brightness: brightness,
  trueBlack: trueBlack,
);

Future<void> _choose(WidgetTester tester, String label) async {
  await tester.ensureVisible(_chip(label));
  await tapOn(tester, _chip(label));
}

Future<void> _sortBy(WidgetTester tester, String order) async {
  await tester.ensureVisible(find.textContaining('Sort: '));
  await tapOn(tester, find.textContaining('Sort: '));
  await tapOn(tester, find.text(order).last);
}

void main() {
  group('requests filters', () {
    testWidgets('open on those waiting where the account approves', (
      tester,
    ) async {
      final server = _Server();

      await _open(tester, server);

      expect(server.reads('request').first.query['filter'], ['pending']);
      expect(_selected(tester, 'Waiting for approval'), isTrue);
      expect(_selected(tester, 'All'), isFalse);
    });

    testWidgets('name every state in words with an icon', (tester) async {
      await _open(tester, _Server());

      for (final (label, icon) in [
        ('All', Icons.list_alt),
        ('Waiting for approval', Icons.schedule),
        ('Approved, not yet available', Icons.thumb_up_outlined),
        ('Available', Icons.check_circle_outline),
        ('Failed', Icons.error_outline),
      ]) {
        expect(
          find.descendant(of: _chip(label), matching: find.byIcon(icon)),
          findsOneWidget,
          reason: label,
        );
      }
      expect(find.text('Declined'), findsNothing);
    });

    testWidgets('ask for the failed ones and show them', (tester) async {
      final server = _Server();
      await _open(tester, server);

      await _choose(tester, 'Failed');

      expect(server.lastAsked['filter'], ['failed']);
      expect(_selected(tester, 'Failed'), isTrue);
      expect(_selected(tester, 'Waiting for approval'), isFalse);
      expect(inList('Failed'), findsOneWidget);
    });

    testWidgets('ask for all of them with no filter', (tester) async {
      final server = _Server();
      await _open(tester, server);

      await _choose(tester, 'All');

      expect(server.lastAsked, isNot(contains('filter')));
      expect(find.textContaining('Requested by'), findsWidgets);
    });

    for (final (label, filter, sentence) in [
      (
        'Waiting for approval',
        'pending',
        'There are no requests waiting for approval.',
      ),
      ('Available', 'available', 'There are no available requests.'),
    ]) {
      testWidgets('say which filter found nothing, $filter', (tester) async {
        final server = _Server()
          ..set('GET api/v1/request', ok(fixture('requests_member_completed')));
        await _open(tester, server);
        await _choose(tester, 'Failed');
        await _choose(tester, label);

        expect(find.text(sentence), findsOneWidget);
      });
    }

    testWidgets('say which type found nothing', (tester) async {
      final server = _Server()
        ..set('GET api/v1/request', ok(fixture('requests_member_completed')));
      await _open(tester, server);
      await _choose(tester, 'All');
      await _choose(tester, 'Series');

      expect(find.text('There are no series requests.'), findsOneWidget);
      await _choose(tester, 'Failed');
      expect(find.text('There are no failed series requests.'), findsOneWidget);
    });

    testWidgets('read nothing again where the chosen state is the shown one', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server);
      final before = server.reads('request').length;

      await _choose(tester, 'Waiting for approval');

      expect(server.reads('request'), hasLength(before));
    });

    testWidgets('offer all requests where the server rejects the type', (
      tester,
    ) async {
      final server = _Server(refusesType: true);
      await _open(tester, server);

      await _choose(tester, 'Movies');

      expect(
        find.text(
          'This server did not accept the filter or the order that was chosen.',
        ),
        findsOneWidget,
      );
      await tapOn(tester, find.text('Show all requests'));
      expect(server.lastAsked, isNot(contains('mediaType')));
      expect(server.lastAsked, isNot(contains('filter')));
      expect(find.textContaining('Requested by'), findsWidgets);
    });

    testWidgets('narrow to movies and back with the same chip', (tester) async {
      final server = _Server();
      await _open(tester, server);

      await _choose(tester, 'Movies');
      expect(server.lastAsked['mediaType'], ['movie']);
      expect(_selected(tester, 'Movies'), isTrue);

      await _choose(tester, 'Series');
      expect(server.lastAsked['mediaType'], ['tv']);
      expect(_selected(tester, 'Movies'), isFalse);

      await _choose(tester, 'Series');
      expect(server.lastAsked, isNot(contains('mediaType')));
    });

    testWidgets('sort by the last change, oldest first', (tester) async {
      final server = _Server();
      await _open(tester, server);

      await _sortBy(tester, 'Changed, oldest first');

      expect(server.lastAsked['sort'], ['modified']);
      expect(server.lastAsked['sortDirection'], ['asc']);
      expect(find.byTooltip('Sort: Changed, oldest first'), findsOneWidget);
    });

    testWidgets('sort back to the newest added leaves the server order', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server);
      await _sortBy(tester, 'Changed, oldest first');

      await _sortBy(tester, 'Added, newest first');

      expect(server.lastAsked, isNot(contains('sort')));
      expect(server.lastAsked, isNot(contains('sortDirection')));
    });

    testWidgets('keep the choice where the screen is left and opened again', (
      tester,
    ) async {
      final server = _Server();
      final router = await openSeerr(tester, server, at: 'seerr/discover');
      unawaited(router.push('/instances/i1/seerr/requests'));
      await settle(tester);
      await _choose(tester, 'Failed');
      await _choose(tester, 'Movies');

      router.pop();
      await settle(tester);
      unawaited(router.push('/instances/i1/seerr/requests'));
      await settle(tester);

      expect(server.lastAsked['filter'], ['failed']);
      expect(server.lastAsked['mediaType'], ['movie']);
      expect(_selected(tester, 'Failed'), isTrue);
    });

    testWidgets('offer no choice of whose to an account that sees its own', (
      tester,
    ) async {
      final server = _Server(me: _memberWith(Bits.request));

      await _open(tester, server);

      expect(
        find.text('This account sees only its own requests.'),
        findsOneWidget,
      );
      expect(_chip("Everyone's"), findsNothing);
      expect(_chip('Mine'), findsNothing);
      expect(server.lastAsked, isNot(contains('requestedBy')));
      expect(server.lastAsked, isNot(contains('filter')));
      expect(_selected(tester, 'All'), isTrue);
    });

    testWidgets(
      'offer whose to an account that views requests (rights edited in a recorded copy)',
      (tester) async {
        final server = _Server(
          me: _memberWith(Bits.request | Bits.requestView),
        );
        await _open(tester, server);

        expect(
          find.text('This account sees only its own requests.'),
          findsNothing,
        );
        expect(_selected(tester, "Everyone's"), isTrue);
        expect(server.lastAsked, isNot(contains('requestedBy')));
        expect(server.lastAsked, isNot(contains('filter')));

        await _choose(tester, 'Mine');

        expect(server.lastAsked['requestedBy'], [
          '${recorded('auth_me_member')['id']}',
        ]);
        expect(_selected(tester, 'Mine'), isTrue);

        await _choose(tester, "Everyone's");

        expect(server.lastAsked, isNot(contains('requestedBy')));
      },
    );

    testWidgets('say what the account may see where the server refuses', (
      tester,
    ) async {
      final server = _Server()
        ..set('GET api/v1/request', answered(403, fixture('delete_refused')));

      await _open(tester, server);

      expect(
        find.text('Your account may only see its own requests.'),
        findsOneWidget,
      );
      expect(_chip('Failed'), findsOneWidget);
    });

    testWidgets('keep the controls where nothing is listed', (tester) async {
      final server = _Server()
        ..set('GET api/v1/request', ok(fixture('requests_member_completed')));

      await _open(tester, server);

      expect(_chip('Failed'), findsOneWidget);
      await _choose(tester, 'Failed');
      expect(server.lastAsked['filter'], ['failed']);
    });

    for (final (brightness, trueBlack) in [
      (Brightness.light, false),
      (Brightness.dark, false),
      (Brightness.dark, true),
    ]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets(
          'fit 320 dp at $scale times text, $brightness${trueBlack ? ' true black' : ''}',
          (tester) async {
            final server = _Server();
            await _open(
              tester,
              server,
              size: const Size(320, 640),
              textScale: scale,
              brightness: brightness,
              trueBlack: trueBlack,
            );

            expect(tester.takeException(), isNull);
            for (final label in ['Waiting for approval', 'Failed', 'Movies']) {
              await tester.ensureVisible(_chip(label));
              expect(_chip(label), findsOneWidget);
            }
            await _choose(tester, 'Approved, not yet available');
            expect(tester.takeException(), isNull);
            await tester.ensureVisible(find.textContaining('Sort: '));
            await tapOn(tester, find.textContaining('Sort: '));
            expect(find.text('Changed, oldest first'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('show the whole of each chip at large text', (tester) async {
      await _open(tester, _Server(), size: const Size(320, 2000), textScale: 3);

      expectChipLabelsFit([
        'All',
        'Waiting for approval',
        'Approved, not yet available',
        'Available',
        'Failed',
      ]);
    });
  });
}
