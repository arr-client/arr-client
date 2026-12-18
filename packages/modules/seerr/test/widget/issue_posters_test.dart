import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/src/screens/manage/listing_controller.dart';
import 'package:ui/testing/text_fits.dart';

import '../contract/support.dart';
import 'support.dart';

class _Server extends FakeSeerr {
  _Server({this.issues, this.gate, this.refused = const {}});

  final List<Object?>? issues;

  final Completer<void>? gate;

  final Set<String> refused;

  var inflight = 0;

  var peak = 0;

  bool _isTitle(ServiceRequest request) =>
      request.path.startsWith('api/v1/movie/') ||
      request.path.startsWith('api/v1/tv/');

  @override
  Future<Answer> send(ServiceRequest request) async {
    final title = _isTitle(request);
    if (title) {
      inflight++;
      if (inflight > peak) peak = inflight;
    }
    final answer = await super.send(request);
    if (title) {
      await gate?.future;
      inflight--;
    }
    return answer;
  }

  @override
  Answer decide(ServiceRequest request) {
    if (request.method != HttpMethod.get) return super.decide(request);
    if (refused.contains(request.path)) {
      return answered(500, '{"message":"x"}');
    }
    if (on.containsKey('GET ${request.path}')) return super.decide(request);
    switch (request.path) {
      case 'api/v1/auth/me':
        return json({...recorded('auth_me_admin'), 'permissions': Bits.admin});
      case 'api/v1/issue/count':
        return ok(fixture('issue_count'));
      case 'api/v1/issue':
        final list = issues;
        if (list == null) return ok(fixture('issues_open'));
        return json({
          'pageInfo': {'pages': 1, 'pageSize': 20, 'results': list.length},
          'results': list,
        });
      case 'api/v1/issue/4':
        return ok(fixture('issue'));
      case 'api/v1/issue/3':
        return json({...results('issues_open').first, 'comments': <Object?>[]});
    }
    if (request.path.startsWith('api/v1/movie/')) {
      return ok(fixture('movie_requested'));
    }
    if (request.path.startsWith('api/v1/tv/')) return ok(fixture('tv'));
    return super.decide(request);
  }

  List<ServiceRequest> get titleReads => [
    for (final request in this.requests)
      if (request.method == HttpMethod.get && _isTitle(request)) request,
  ];
}

Future<GoRouter> _open(
  WidgetTester tester,
  FakeSeerr server, {
  String at = 'seerr/issues',
  Size size = const Size(400, 3000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  ArtworkLoader? artwork,
  _Clock? clock,
}) => openSeerr(
  tester,
  server,
  at: at,
  size: size,
  textScale: textScale,
  brightness: brightness,
  trueBlack: trueBlack,
  artwork: artwork,
  overrides: [
    if (clock != null) listClockProvider.overrideWithValue(clock.read),
  ],
);

class _Clock {
  var now = DateTime.utc(2026, 12, 17, 10);

  DateTime read() => now;
}

Future<void> _wait(WidgetTester tester, _Clock clock, int seconds) async {
  clock.now = clock.now.add(Duration(seconds: seconds));
  await tester.pump(Duration(seconds: seconds));
  await tester.pump();
  await tester.pump();
}

Finder _showTitle({bool offstage = true}) =>
    find.text('Show title', skipOffstage: offstage);

List<Object?> _many(int count) {
  final base = results('issues_open').first;
  return [
    for (var index = 0; index < count; index++)
      {
        ...base,
        'id': 1000 + index,
        'media': {
          ...base['media']! as Map<String, Object?>,
          'mediaType': 'movie',
          'tmdbId': 5000 + index,
        },
      },
  ];
}

String _where(GoRouter router) =>
    router.routerDelegate.currentConfiguration.last.matchedLocation;

void main() {
  group('issue rows with the poster of the title', () {
    testWidgets('read a title once for the issues that share it', (
      tester,
    ) async {
      final server = _Server();

      await _open(tester, server);

      expect(server.reads('tv/1396'), hasLength(1));
      expect(server.reads('movie/603'), hasLength(1));
      expect(_showTitle(), findsNWidgets(4));
      expect(find.text('redacted-89'), findsNWidgets(3));
      expect(find.text('Series · 2005'), findsNWidgets(3));
      expect(find.text('Reading the title'), findsNothing);
      expect(find.textContaining('Movie, TMDB'), findsNothing);
    });

    testWidgets('say the title was not read and keep the row', (tester) async {
      final server = _Server(refused: {'api/v1/tv/1396'});

      await _open(tester, server);

      expect(find.text('Title not read: Series, TMDB 1396'), findsNWidgets(3));
      expect(find.text('Reading the title'), findsNothing);
      expect(inList('Open'), findsNWidgets(4));
      expect(_showTitle(), findsNWidgets(4));
      expect(find.text('Season 1, episode 2'), findsOneWidget);
      expect(find.text('redacted-13'), findsOneWidget);
      expect(server.reads('tv/1396'), hasLength(1));
    });

    testWidgets('try a title that was not read again on refresh', (
      tester,
    ) async {
      final server = _Server(refused: {'api/v1/tv/1396'});
      await _open(tester, server);

      server.refused.clear();
      await tapOn(tester, find.byIcon(Icons.refresh));

      expect(server.reads('tv/1396'), hasLength(2));
      expect(find.text('Title not read: Series, TMDB 1396'), findsNothing);
      expect(find.text('redacted-89'), findsNWidgets(3));
    });

    testWidgets('say it is being read until the answer comes', (tester) async {
      final gate = Completer<void>();
      final server = _Server(gate: gate);

      await _open(tester, server);

      expect(find.text('Reading the title'), findsNWidgets(4));
      expect(_showTitle(), findsNWidgets(4));

      gate.complete();
      await settle(tester);

      expect(find.text('Reading the title'), findsNothing);
    });

    testWidgets('show the poster when artwork is on', (tester) async {
      final artwork = RecordingArtwork(on: true);

      await _open(tester, _Server(), artwork: artwork);

      expect(find.byType(Image), findsWidgets);
      expect(artwork.asked, isNotEmpty);
    });

    testWidgets('show the placeholder and show no image when artwork is off', (
      tester,
    ) async {
      final artwork = RecordingArtwork(on: false);

      await _open(tester, _Server(), artwork: artwork);

      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.theaters_outlined), findsNWidgets(3));
      expect(find.byIcon(Icons.movie_outlined), findsOneWidget);
      expect(find.text('redacted-89'), findsNWidgets(3));
    });

    testWidgets('ask for no image of a title that was not read', (
      tester,
    ) async {
      final artwork = RecordingArtwork(on: true);

      await _open(
        tester,
        _Server(refused: {'api/v1/tv/1396', 'api/v1/movie/603'}),
        artwork: artwork,
      );

      expect(artwork.asked, isEmpty);
      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.theaters_outlined), findsNWidgets(3));
    });

    testWidgets('read titles only for the rows that are built, a few at once', (
      tester,
    ) async {
      final gate = Completer<void>();
      final server = _Server(issues: _many(200), gate: gate);

      await _open(tester, server, size: const Size(400, 2400));

      final built = _showTitle(offstage: false).evaluate().length;
      expect(built, greaterThan(8));
      expect(built, lessThan(200));
      expect(server.peak, 4);
      expect(server.inflight, 4);

      gate.complete();
      await settle(tester);

      expect(server.peak, 4);
      expect(server.titleReads.length, built);
      expect(server.titleReads.length, lessThan(200));
    });

    testWidgets('do not start the reads of rows that were scrolled away', (
      tester,
    ) async {
      final gate = Completer<void>();
      final server = _Server(issues: _many(200), gate: gate);
      await _open(tester, server, size: const Size(400, 2400));
      final built = _showTitle(offstage: false).evaluate().length;
      expect(built, greaterThan(8));
      expect(server.inflight, 4);

      await tester.drag(find.byType(ListView).last, const Offset(0, -200000));
      await tester.pump();
      gate.complete();
      await settle(tester);

      for (var index = 4; index < built; index++) {
        expect(
          server.reads('movie/${5000 + index}'),
          isEmpty,
          reason: 'row $index left the screen before its read started',
        );
      }
      expect(server.reads('movie/5000'), hasLength(1));
      expect(server.reads('movie/5003'), hasLength(1));
    });

    testWidgets('a poll reads the list again and no title that is read', (
      tester,
    ) async {
      final server = _Server();
      final clock = _Clock();
      await _open(tester, server, clock: clock);
      final lists = server.reads('issue').length;
      final titles = server.titleReads.length;

      await _wait(tester, clock, 30);

      expect(server.reads('issue').length, lists + 1);
      expect(server.titleReads.length, titles);
      expect(find.text('redacted-89'), findsNWidgets(3));
      expect(find.text('Reading the title'), findsNothing);
    });

    testWidgets('a poll does not start the reads of rows scrolled away', (
      tester,
    ) async {
      final gate = Completer<void>();
      final server = _Server(issues: _many(200), gate: gate);
      final clock = _Clock();
      await _open(tester, server, size: const Size(400, 2400), clock: clock);
      final built = _showTitle(offstage: false).evaluate().length;
      await tester.drag(find.byType(ListView).last, const Offset(0, -200000));
      await tester.pump();
      gate.complete();
      await settle(tester);

      await _wait(tester, clock, 30);

      for (var index = 4; index < built; index++) {
        expect(server.reads('movie/${5000 + index}'), isEmpty);
      }
    });

    testWidgets('a poll does not retry a title that was not read', (
      tester,
    ) async {
      final server = _Server(refused: {'api/v1/tv/1396'});
      final clock = _Clock();
      await _open(tester, server, clock: clock);
      server.refused.clear();

      await _wait(tester, clock, 30);
      await _wait(tester, clock, 60);

      expect(server.reads('tv/1396'), hasLength(1));
      expect(find.text('Title not read: Series, TMDB 1396'), findsNWidgets(3));

      await tapOn(tester, find.byIcon(Icons.refresh));

      expect(server.reads('tv/1396'), hasLength(2));
      expect(find.text('Title not read: Series, TMDB 1396'), findsNothing);
      expect(find.text('redacted-89'), findsNWidgets(3));
    });

    testWidgets('read more titles only as more rows are built', (tester) async {
      final server = _Server(issues: _many(200));
      await _open(tester, server, size: const Size(400, 2400));
      final before = server.titleReads.length;

      await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
      await settle(tester);

      expect(server.titleReads.length, greaterThan(before));
      expect(server.titleReads.length, lessThan(200));
    });

    testWidgets('open the issue from the row and the title from its button', (
      tester,
    ) async {
      final router = await _open(tester, _Server());

      await tapOn(tester, find.text('Season 1, episode 2'));
      expect(_where(router), '/instances/i1/seerr/issues/3');

      router.pop();
      await settle(tester);
      await tapOn(tester, _showTitle().first);
      expect(_where(router), '/instances/i1/seerr/titles/series/1396');
    });

    testWidgets('keep a target of 48 dp for the button', (tester) async {
      await _open(tester, _Server(), size: const Size(320, 3000));

      for (final element in find.byType(TextButton).evaluate()) {
        final size = tester.getSize(find.byWidget(element.widget));
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
    });

    testWidgets('speak status, title, type, scope, reporter, day', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _Server());

      final row = find
          .ancestor(
            of: find.text('Season 1, episode 2'),
            matching: find.byType(InkWell),
          )
          .first;
      final node = tester.getSemantics(row);
      final label = node.label;
      final order = [
        'Open',
        'redacted-89',
        'Series · 2005',
        'Video',
        'Season 1, episode 2',
        'Reported by',
        '2026',
      ].map(label.indexOf).toList();

      expect(order, everyElement(isNonNegative));
      expect(order, orderedEquals([...order]..sort()));
      expect(node.hintOverrides?.onTapHint, 'Opens the issue');
      expect(find.bySemanticsLabel('Show title redacted-89'), findsNWidgets(3));
      handle.dispose();
    });

    for (final (name, brightness, trueBlack) in [
      ('light', Brightness.light, false),
      ('dark', Brightness.dark, false),
      ('true black', Brightness.dark, true),
    ]) {
      for (var step = 4; step <= 12; step++) {
        final scale = step * 0.25;
        testWidgets('fit 320 dp at $scale times text, $name', (tester) async {
          await _open(
            tester,
            _Server(refused: {'api/v1/movie/603'}),
            size: const Size(320, 30000),
            textScale: scale,
            brightness: brightness,
            trueBlack: trueBlack,
          );

          expect(tester.takeException(), isNull);
          for (final text in [
            find.text('redacted-89'),
            find.text('Title not read: Movie, TMDB 603'),
            find.text('Season 1, episode 2'),
            find.text('Show title'),
            find.text('Video'),
            find.text('Open'),
          ]) {
            expectTextFits(text);
          }
          for (final poster in find.byType(SizedBox).evaluate()) {
            final box = poster.renderObject! as RenderBox;
            if (box.size.width == 56) {
              expect(box.size.width, lessThanOrEqualTo(320 / 3));
            }
          }
        });
      }
    }
  });

  group('the issue page', () {
    testWidgets('reads its title once when opened directly', (tester) async {
      final server = _Server();

      await _open(tester, server, at: 'seerr/issues/3');

      expect(server.reads('tv/1396'), hasLength(1));
      expect(server.titleReads, hasLength(1));
      expect(find.text('redacted-89'), findsOneWidget);
    });

    testWidgets('reads no title again when opened from a row', (tester) async {
      final server = _Server();
      await _open(tester, server);
      expect(server.reads('tv/1396'), hasLength(1));

      await tapOn(tester, find.text('Season 1, episode 2'));

      expect(server.reads('issue/3'), hasLength(1));
      expect(server.reads('tv/1396'), hasLength(1));
      expect(server.reads('movie/603'), hasLength(1));
      expect(find.text('redacted-89'), findsWidgets);
      expect(find.text('Resolve issue'), findsOneWidget);
    });

    testWidgets('names the title in the confirmation of a write', (
      tester,
    ) async {
      final server = _Server()
        ..set('POST api/v1/issue/3/resolved', ok(fixture('issue_resolved')));
      await _open(tester, server, at: 'seerr/issues/3');

      await tapOn(tester, find.text('Resolve issue'));

      expect(find.textContaining('redacted-89'), findsWidgets);
    });

    testWidgets('shows the poster of the title in its header', (tester) async {
      final server = _Server();

      await _open(tester, server, at: 'seerr/issues/4');

      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.movie_outlined), findsOneWidget);
      expect(find.text('Show title'), findsOneWidget);
    });

    testWidgets('shows the poster image when artwork is on', (tester) async {
      final artwork = RecordingArtwork(on: true);

      await _open(tester, _Server(), at: 'seerr/issues/4', artwork: artwork);

      expect(find.byType(Image), findsOneWidget);
      expect(artwork.asked, hasLength(1));
    });

    testWidgets('keeps the page when the title cannot be read', (tester) async {
      final server = _Server(refused: {'api/v1/movie/10331'});

      await _open(tester, server, at: 'seerr/issues/4');

      expect(find.text('Show title'), findsOneWidget);
      expect(find.byIcon(Icons.movie_outlined), findsOneWidget);
    });
  });
}
