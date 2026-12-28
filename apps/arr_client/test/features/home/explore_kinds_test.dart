library;

import 'dart:async';

import 'package:arr_client/features/home/explore_chips.dart';
import 'package:arr_client/features/home/explore_page.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'services_strip_test.dart' show noon;
import 'support.dart';

final _read = DateTime.utc(2026, 11, 26, 11);

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.library,
};

ItemRef _ref(String instance, MediaKind kind, int id) =>
    ItemRef(instanceId: instance, kind: kind, remoteId: id);

Movie _movie(
  String instance,
  int id,
  String title, {
  int? minutes,
  List<String> genres = const [],
}) => Movie(
  ref: _ref(instance, MediaKind.movie, id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
  runtime: minutes == null ? null : Duration(minutes: minutes),
  genres: genres,
);

Series _series(String instance, int id, String title, List<String> genres) =>
    Series(
      ref: _ref(instance, MediaKind.series, id),
      title: title,
      sortTitle: title,
      monitored: true,
      state: ItemState.downloaded,
      genres: genres,
    );

Artist _artist(String instance, int id, String title, List<String> genres) =>
    Artist(
      ref: _ref(instance, MediaKind.artist, id),
      title: title,
      sortTitle: title,
      monitored: true,
      state: ItemState.downloaded,
      genres: genres,
    );

Album _album(String instance, int id, String title, List<String> genres) =>
    Album(
      ref: _ref(instance, MediaKind.album, id),
      title: title,
      sortTitle: title,
      monitored: true,
      state: ItemState.downloaded,
      genres: genres,
    );

Book _book(String instance, int id, String title, List<String> genres) => Book(
  ref: _ref(instance, MediaKind.book, id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
  genres: genres,
);

Future<HomeHarness> _open(
  WidgetTester tester,
  List<LibraryItem> Function(String id) items,
) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: const Size(400, 6000),
    offers: _offers,
  );
  home.server('Films').library.cached = Cached(
    items(home.ids['Films']!),
    fetchedAt: _read,
  );
  await home.pump(tester);
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  return home;
}

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.app.stop(tester);
}

Finder _chip(String label) =>
    find.widgetWithText(ExploreChip, label, skipOffstage: false);

String _uri(WidgetTester tester) =>
    GoRouterState.of(tester.element(find.byType(ExplorePage))).uri.toString();

Finder _cards() => find.byWidgetPredicate(
  (widget) =>
      widget is PosterCard &&
      switch (widget.key) {
        ValueKey(value: ('explore', _, _)) => true,
        _ => false,
      },
  skipOffstage: false,
);

List<String> _titles(WidgetTester tester) => [
  for (final widget in tester.widgetList<PosterCard>(_cards())) widget.title,
];

Finder _railHeading(String title) =>
    find.descendant(of: find.byType(ExplorePage), matching: find.text(title));

List<LibraryItem> _lengths(String id) => [
  _movie(id, 1, 'Short A', minutes: 80),
  _movie(id, 2, 'Short B', minutes: 90),
  _movie(id, 3, 'Short C', minutes: 99),
  _movie(id, 4, 'Mid A', minutes: 100),
  _movie(id, 5, 'Mid B', minutes: 115),
  _movie(id, 6, 'Mid C', minutes: 130),
  _movie(id, 7, 'Long A', minutes: 131),
  _movie(id, 8, 'Long B', minutes: 150),
  _movie(id, 9, 'Long C', minutes: 180),
];

void main() {
  group('the three lengths', () {
    for (final (label, route, title, names) in [
      (
        'Under 100 min, 3 movies',
        'short',
        'Under 100 min',
        ['Short A', 'Short B', 'Short C'],
      ),
      (
        '100 to 130 min, 3 movies',
        'medium',
        '100 to 130 min',
        ['Mid A', 'Mid B', 'Mid C'],
      ),
      (
        'Over 130 min, 3 movies',
        'long',
        'Over 130 min',
        ['Long A', 'Long B', 'Long C'],
      ),
    ]) {
      testWidgets('$label opens its own page of movies', (tester) async {
        final home = await _open(tester, _lengths);

        expect(_chip(label), findsOneWidget);
        await tester.tap(_chip(label));
        await tester.pumpAndSettle();

        expect(_uri(tester), '/explore?length=$route');
        expect(
          find.descendant(of: find.byType(AppBar), matching: find.text(title)),
          findsOneWidget,
        );
        expect(_titles(tester), names);
        await _finish(tester, home);
      });
    }

    testWidgets('the three chips are all on Home, in that order', (
      tester,
    ) async {
      final home = await _open(tester, _lengths);

      final short = tester.getTopLeft(_chip('Under 100 min, 3 movies'));
      final mid = tester.getTopLeft(_chip('100 to 130 min, 3 movies'));
      final long = tester.getTopLeft(_chip('Over 130 min, 3 movies'));
      expect(short.dy < mid.dy || short.dx < mid.dx, isTrue);
      expect(mid.dy < long.dy || mid.dx < long.dx, isTrue);
      await _finish(tester, home);
    });
  });

  testWidgets('going back from a page leaves the choice on Home', (
    tester,
  ) async {
    final home = await _open(tester, _lengths);

    await tester.tap(_chip('Over 130 min, 3 movies'));
    await tester.pumpAndSettle();
    expect(find.byType(ExplorePage), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(ExplorePage), findsNothing);
    expect(_chip('Over 130 min, 3 movies'), findsOneWidget);
    expect(find.text('Explore your library'), findsOneWidget);
    await _finish(tester, home);
  });

  group('the rails of a genre', () {
    List<LibraryItem> mixed(String id) => [
      _movie(id, 1, 'Film One', genres: ['Rock']),
      _movie(id, 2, 'Film Two', genres: ['Rock']),
      _series(id, 3, 'The Show', ['Rock']),
      _artist(id, 4, 'The Band', ['Rock']),
      _album(id, 5, 'The Record', ['Rock']),
      _book(id, 6, 'The Novel', ['Rock']),
    ];

    testWidgets('are Movies, Series, Artists, Albums and Books, each with '
        'its count', (tester) async {
      final home = await _open(tester, mixed);

      await tester.tap(_chip('Rock, 6 titles'));
      await tester.pumpAndSettle();

      for (final heading in [
        'Movies',
        'Series',
        'Artists',
        'Albums',
        'Books',
      ]) {
        expect(_railHeading(heading), findsOneWidget);
      }
      expect(_railHeading('2 titles'), findsOneWidget);
      expect(_railHeading('1 title'), findsNWidgets(4));
      expect(find.bySemanticsLabel('Movies, 2 titles'), findsOneWidget);
      expect(find.bySemanticsLabel('Artists, 1 title'), findsOneWidget);
      final rails = tester.widgetList<PosterRail>(find.byType(PosterRail));
      expect(
        [for (final rail in rails) rail.title],
        ['Movies', 'Series', 'Artists', 'Albums', 'Books'],
      );
      expect([for (final rail in rails) rail.itemCount], [2, 1, 1, 1, 1]);
      expect(
        [for (final rail in rails) rail.square],
        [false, false, true, true, false],
      );
      await _finish(tester, home);
    });

    testWidgets('give music square covers and books and films tall posters', (
      tester,
    ) async {
      final home = await _open(tester, mixed);

      await tester.tap(_chip('Rock, 6 titles'));
      await tester.pumpAndSettle();

      Size posterOf(String title) => tester.getSize(
        find.descendant(
          of: find.byWidgetPredicate(
            (widget) => widget is PosterCard && widget.title == title,
          ),
          matching: find.byType(ArtworkPoster),
        ),
      );
      final band = posterOf('The Band');
      final record = posterOf('The Record');
      final novel = posterOf('The Novel');
      final film = posterOf('Film One');
      expect(band.height, band.width);
      expect(record.height, record.width);
      expect(novel.height, closeTo(novel.width * 1.5, 0.5));
      expect(film.height, closeTo(film.width * 1.5, 0.5));
      await _finish(tester, home);
    });
  });

  test('the singular forms read one title and one movie', () {
    final strings = lookupAppLocalizations(const Locale('en'));

    expect(strings.exploreTitleCount(1), '1 title');
    expect(strings.exploreTitleCount(2), '2 titles');
    expect(strings.exploreMovieCount(1), '1 movie');
    expect(strings.exploreMovieCount(3), '3 movies');
  });

  group('genre names in the link', () {
    for (final name in [
      'Sci-Fi & Fantasy',
      'a=b',
      'Rock/Pop',
      'Café 日本',
      '100% Fun?',
    ]) {
      testWidgets('"$name" opens its own page', (tester) async {
        final home = await _open(
          tester,
          (id) => [
            for (var i = 1; i <= 3; i++)
              _movie(id, i, 'Film $i', genres: [name]),
          ],
        );

        await tester.tap(_chip('$name, 3 titles'));
        await tester.pumpAndSettle();

        expect(
          GoRouterState.of(tester.element(find.byType(ExplorePage)))
              .uri
              .queryParameters['genre'],
          name,
        );
        expect(
          find.descendant(of: find.byType(AppBar), matching: find.text(name)),
          findsOneWidget,
        );
        expect(_titles(tester), ['Film 1', 'Film 2', 'Film 3']);
        await _finish(tester, home);
        unawaited(Future<void>.value());
      });
    }
  });
}
