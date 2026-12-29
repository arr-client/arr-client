import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

typedef _Map = Map<String, Object?>;

const _movie = 'seerr/titles/movie/155';

FakeSeerr _server({List<_Map>? similar, List<_Map>? recommended}) => FakeSeerr()
  ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
  ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
  ..set('GET api/v1/settings/public', ok(fixture('settings_public')))
  ..set('GET api/v1/movie/155', ok(fixture('movie_credits')))
  ..set(
    'GET api/v1/movie/155/similar',
    similar == null ? ok(fixture('similar_movie')) : _page(similar),
  )
  ..set(
    'GET api/v1/movie/155/recommendations',
    recommended == null
        ? ok(fixture('recommendations_movie'))
        : _page(recommended),
  );

Answer _page(List<_Map> results) => json({
  'page': 1,
  'totalPages': 1,
  'totalResults': results.length,
  'results': results,
});

Future<GoRouter> _open(
  WidgetTester tester,
  FakeSeerr server, {
  required String at,
  bool artwork = true,
  double textScale = 1,
  Size size = const Size(400, 3000),
}) => openSeerr(
  tester,
  server,
  at: at,
  size: size,
  textScale: textScale,
  artwork: RecordingArtwork(on: artwork),
);

Finder _cards(String title) => find.byWidgetPredicate(
  (widget) => widget is PosterCard && widget.title == title,
  skipOffstage: false,
);

Finder _heroIn(Finder card) => find.descendant(
  of: card,
  matching: find.byType(Hero, skipOffstage: false),
  skipOffstage: false,
);

Finder _anyHero() => find.byType(Hero);

String _titleOf(_Map result) => result['title']! as String;

Future<void> _flight(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void _reduceMotion(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

void main() {
  group('a title rail poster', () {
    final base = results('similar_movie');
    final other = results('recommendations_movie');

    testWidgets('is a plain poster until it is tapped', (tester) async {
      await _open(tester, _server(), at: _movie);

      expect(find.byType(PosterCard), findsWidgets);
      expect(
        find.descendant(
          of: find.byType(PosterCard),
          matching: find.byType(Hero),
        ),
        findsNothing,
      );
    });

    testWidgets('carries the tag of the Seerr title header when tapped', (
      tester,
    ) async {
      await _open(tester, _server(), at: _movie);
      final card = _cards(_titleOf(base.first)).first;

      await tester.tap(card);
      await _flight(tester);

      expect(_heroIn(card), findsOneWidget);
      expect(tester.widget<Hero>(_heroIn(card)).tag, (
        'title-poster',
        DiscoveryMediaType.movie,
        base.first['id'],
      ));
      expect(tester.takeException(), isNull);
      await settle(tester);
    });

    testWidgets('the same title in two rails never shares a tag', (
      tester,
    ) async {
      final shared = base.take(4).toList();
      final server = _server(similar: shared, recommended: shared);
      await _open(tester, server, at: _movie);
      final twice = _cards(_titleOf(shared.first));
      expect(twice, findsNWidgets(2));

      await tester.tap(twice.first);
      await _flight(tester);

      expect(_heroIn(twice.first), findsOneWidget);
      expect(_heroIn(twice.last), findsNothing);
      expect(tester.takeException(), isNull);
      await settle(tester);
    });

    testWidgets('the poster of the page itself is never a Hero', (
      tester,
    ) async {
      final self = {...base.first, 'id': 155};
      final server = _server(
        similar: [self, ...base.skip(1).take(3)],
        recommended: other.take(3).toList(),
      );
      await _open(tester, server, at: _movie);
      final card = _cards(_titleOf(self)).first;
      expect(_anyHero(), findsOneWidget);

      await tester.tap(card);
      await _flight(tester);

      expect(_heroIn(card), findsNothing);
      expect(tester.takeException(), isNull);
      await settle(tester);
    });

    testWidgets('is not a Hero with Remove animations on', (tester) async {
      _reduceMotion(tester);
      await _open(tester, _server(), at: _movie);
      final card = _cards(_titleOf(base.first)).first;

      await tester.tap(card);
      await _flight(tester);

      expect(_heroIn(card), findsNothing);
      expect(tester.takeException(), isNull);
      await settle(tester);
    });

    testWidgets('is not a Hero with artwork off', (tester) async {
      await _open(tester, _server(), at: _movie, artwork: false);
      final card = _cards(_titleOf(base.first)).first;

      await tester.tap(card);
      await _flight(tester);

      expect(_heroIn(card), findsNothing);
      expect(tester.takeException(), isNull);
      await settle(tester);
    });

    for (final scale in [1.0, 3.0]) {
      testWidgets('flies without an error at text $scale', (tester) async {
        await _open(tester, _server(), at: _movie, textScale: scale);
        await tester.scrollUntilVisible(
          find.text('More like this'),
          50,
          maxScrolls: 200,
          scrollable: find.byType(Scrollable).first,
        );
        await settle(tester);
        final card = _cards(_titleOf(base.first)).first;
        await tester.ensureVisible(card);
        await tester.tap(card);
        await _flight(tester);

        expect(_heroIn(card), findsOneWidget);
        expect(tester.takeException(), isNull);
        await settle(tester);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('going back keeps the page and raises no error', (
      tester,
    ) async {
      final router = await _open(tester, _server(), at: _movie);
      final card = _cards(_titleOf(base.first)).first;

      await tester.tap(card);
      await settle(tester);
      router.pop();
      await settle(tester);

      expect(_cards(_titleOf(base.first)), findsWidgets);
      expect(_heroIn(_cards(_titleOf(base.first)).first), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
