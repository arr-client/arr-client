library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart' show settle;
import '../../text_fits.dart';
import '../home/support.dart' show ArtworkSpy;
import 'support.dart' show film, show;
import 'tab_support.dart';

final _noon = DateTime(2026, 12, 24, 12);

const _drama = DiscoveryFacet(
  kind: DiscoveryFacetKind.genre,
  id: 18,
  name: 'Drama',
);
const _comedy = DiscoveryFacet(
  kind: DiscoveryFacetKind.genre,
  id: 35,
  name: 'Comedy',
);
const _horror = DiscoveryFacet(
  kind: DiscoveryFacetKind.genre,
  id: 27,
  name: 'Horror',
);
const _crime = DiscoveryFacet(
  kind: DiscoveryFacetKind.genre,
  id: 80,
  name: 'Crime',
);
const _war = DiscoveryFacet(
  kind: DiscoveryFacetKind.genre,
  id: 10752,
  name: 'War',
);

const _topMovies = 'Top rated movies';
const _topSeries = 'Top rated series';
const _newMovies = 'Just released movies';
const _newSeries = 'Just released series';

const _all = [_topMovies, _topSeries, _newMovies, _newSeries];

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

bool _networkImage(Widget widget) =>
    widget is Image && widget.image is NetworkImage;

TabLibrary _radarr(FakeLibrary library) =>
    (name: 'Radarr', category: ModuleCategory.movies, library: library);

TabLibrary _sonarr(FakeLibrary library) =>
    (name: 'Sonarr', category: ModuleCategory.series, library: library);

const _series = DiscoveryMediaType.series;
const _movie = DiscoveryMediaType.movie;

void _seed(TabSeerr seerr) {
  seerr
    ..ranks = true
    ..rankedPages[(_movie, DiscoveryOrder.topRated)] = tabPage([
      entry(101, 'Gem Film', rating: 9.1, poster: 'gem'),
      entry(102, 'Second Film', rating: 8.8),
      entry(100, 'Owned Top', rating: 8.7),
      entry(
        104,
        'Ready Film',
        rating: 8.1,
        availability: Availability.available,
      ),
    ])
    ..rankedPages[(_series, DiscoveryOrder.topRated)] = tabPage([
      entry(201, 'Gem Show', type: _series, rating: 9.4),
      entry(202, 'Held Show Copy', type: _series, rating: 9.0),
    ])
    ..rankedPages[(_movie, DiscoveryOrder.justReleased)] = tabPage([
      entry(
        301,
        'Fresh Film',
        releaseDate: DateTime(2026, 12, 22),
        rating: 6.5,
      ),
      entry(302, 'Fresher Film', releaseDate: DateTime(2026, 12, 23)),
    ])
    ..rankedPages[(_series, DiscoveryOrder.justReleased)] = tabPage([
      entry(
        401,
        'Fresh Show',
        type: _series,
        releaseDate: DateTime(2026, 12, 21),
      ),
    ])
    ..genreAnswers[_movie] = const Ok([_drama, _comedy, _horror, _war])
    ..genreAnswers[_series] = const Ok([_drama, _comedy, _crime])
    ..browsed[18] = tabPage([
      entry(501, 'Drama Pick', rating: 7.7),
      entry(100, 'Owned Drama'),
    ])
    ..browsed[35] = tabPage([entry(502, 'Comedy Pick')])
    ..browsed[27] = tabPage([entry(503, 'Horror Pick')])
    ..browsed[80] = tabPage([entry(504, 'Crime Pick', type: _series)]);
}

Future<(TabHarness, FakeLibrary, FakeLibrary)> _open(
  WidgetTester tester, {
  Size size = const Size(400, 6400),
  void Function(TabSeerr seerr)? seed,
  void Function(FakeLibrary movies, FakeLibrary series)? prepare,
  bool bare = false,
  bool artwork = true,
  ArtworkSpy? spy,
  bool pump = true,
  bool trueBlack = false,
  double textScale = 1,
}) async {
  final movies = FakeLibrary();
  final series = FakeLibrary(itemKind: MediaKind.series);
  final home = await TabHarness.start(
    tester,
    size: size,
    seed: seed ?? _seed,
    libraries: [_radarr(movies), _sonarr(series)],
  );
  final radarr = home.libraryIds['Radarr']!;
  final sonarr = home.libraryIds['Sonarr']!;
  movies.items = bare
      ? [film(radarr, 1, 'Owned Plain', tmdb: 100)]
      : [
          film(radarr, 1, 'Owned One', tmdb: 100, genres: ['Drama', 'Comedy']),
          film(radarr, 2, 'Owned Two', tmdb: 98, genres: ['drama ']),
          film(radarr, 3, 'Owned Three', tmdb: 97, genres: ['Horror']),
          film(radarr, 4, 'Owned Four', tmdb: 96, genres: ['Western']),
        ];
  series.items = bare
      ? [show(sonarr, 1, 'Held Show', tmdb: 202, tvdb: 5)]
      : [
          show(
            sonarr,
            1,
            'Held Show',
            tmdb: 202,
            tvdb: 5,
            genres: ['Drama', 'Comedy', 'Crime'],
          ),
        ];
  prepare?.call(movies, series);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  if (pump) {
    await home.pump(
      tester,
      now: _noon,
      trueBlack: trueBlack,
      textScale: textScale,
      overrides: [?spy?.override],
    );
  }
  return (home, movies, series);
}

Finder _rail(String title) => find.byWidgetPredicate(
  (widget) => widget is PosterRail && widget.title == title,
  skipOffstage: false,
);

List<String> _names(WidgetTester tester, String title) => [
  for (final card in tester.widgetList<PosterCard>(
    find.descendant(
      of: _rail(title),
      matching: find.byType(PosterCard, skipOffstage: false),
    ),
  ))
    card.title,
];

Finder _card(String title) => find
    .ancestor(
      of: find.text(title, skipOffstage: false),
      matching: find.byType(PosterCard, skipOffstage: false),
    )
    .first;

Finder _scrollable() => find
    .descendant(
      of: find.byType(DiscoverBrowse),
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _refresh(WidgetTester tester) async {
  unawaited(
    tester
        .state<RefreshIndicatorState>(
          find.descendant(
            of: find.byType(DiscoverBrowse),
            matching: find.byType(RefreshIndicator),
          ),
        )
        .show(),
  );
  await tester.pump();
  await settle(tester);
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _reread(WidgetTester tester) async {
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  testWidgets('four shelves follow the category rails, in a fixed order, '
      'each with the title the server ranked first', (tester) async {
    final (home, _, _) = await _open(tester);

    for (final title in _all) {
      expect(_rail(title), findsOneWidget, reason: title);
    }
    final upcoming = tester.getTopLeft(find.text('Upcoming series')).dy;
    final tops = [
      for (final title in _all) tester.getTopLeft(find.text(title)).dy,
    ];
    expect(tops.first, greaterThan(upcoming));
    expect(tops, [...tops]..sort());
    expect(_names(tester, _topMovies), [
      'Gem Film',
      'Second Film',
      'Ready Film',
    ]);
    expect(_names(tester, _topSeries), ['Gem Show']);
    expect(_names(tester, _newMovies), ['Fresh Film', 'Fresher Film']);
    expect(_names(tester, _newSeries), ['Fresh Show']);
    await home.stop(tester);
  });

  testWidgets('each shelf names its order and where a rating comes from', (
    tester,
  ) async {
    final (home, _, _) = await _open(tester);

    const top =
        'Highest rated first, by TMDB votes. Only titles with at least 200 '
        'votes.';
    const fresh = 'Newest first. Out in the last 14 days.';
    const popular = 'Most popular first. A genre your library holds.';
    for (final (title, note) in [
      (_topMovies, top),
      (_topSeries, top),
      (_newMovies, fresh),
      (_newSeries, fresh),
      ('Drama movies', popular),
      ('Comedy movies', popular),
      ('Comedy series', popular),
    ]) {
      expect(
        find.descendant(
          of: _rail(title),
          matching: find.text(note, skipOffstage: false),
        ),
        findsOneWidget,
        reason: title,
      );
    }
    await home.stop(tester);
  });

  testWidgets('a poster shows the rating that was read, with its star and '
      'in words', (tester) async {
    final (home, _, _) = await _open(tester);

    expect(
      find.descendant(of: _card('Gem Film'), matching: find.text('9.1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _card('Gem Film'), matching: find.byIcon(Icons.star)),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('^Gem Film.*Rated 9.1 out of 10')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _card('Second Film'), matching: find.text('8.8')),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('the shelves ask for the day the clock gives, not the hour', (
    tester,
  ) async {
    final (home, _, _) = await _open(tester);

    expect(
      home.seerr.rankedAsks,
      unorderedEquals([
        for (final order in DiscoveryOrder.values)
          for (final type in DiscoveryMediaType.values)
            (type, order, DateTime(2026, 12, 24)),
      ]),
    );
    await home.stop(tester);
  });

  testWidgets('a title the library holds is left out, and one Seerr says is '
      'ready keeps its Available word', (tester) async {
    final (home, _, _) = await _open(tester);

    expect(find.text('Owned Top', skipOffstage: false), findsNothing);
    expect(find.text('Held Show Copy', skipOffstage: false), findsNothing);
    expect(find.text('Owned Drama', skipOffstage: false), findsNothing);
    expect(
      find.descendant(
        of: _card('Ready Film'),
        matching: find.text('Available'),
      ),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('a shelf holds at most 20 titles', (tester) async {
    final (home, _, _) = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.rankedPages[(_movie, DiscoveryOrder.topRated)] = tabPage([
          for (var n = 0; n < 30; n++) entry(1000 + n, 'Many $n'),
        ]);
      },
    );

    expect(find.bySemanticsLabel('$_topMovies, 20 titles'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('what the library holds does not count against the 20', (
    tester,
  ) async {
    final (home, _, _) = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.rankedPages[(_movie, DiscoveryOrder.topRated)] = tabPage([
          entry(100, 'Held First'),
          for (var n = 0; n < 25; n++) entry(1000 + n, 'Many $n'),
        ]);
      },
    );

    expect(find.bySemanticsLabel('$_topMovies, 20 titles'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a shelf with no title, or only titles the library holds, '
      'leaves no heading', (tester) async {
    final (home, _, _) = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr
          ..rankedPages[(_movie, DiscoveryOrder.justReleased)] = tabPage(
            const [],
          )
          ..rankedPages[(_series, DiscoveryOrder.justReleased)] = tabPage([
            entry(202, 'Held Show Copy', type: _series),
          ]);
      },
    );

    expect(_rail(_newMovies), findsNothing);
    expect(_rail(_newSeries), findsNothing);
    expect(find.text(_newMovies, skipOffstage: false), findsNothing);
    expect(find.text(_newSeries, skipOffstage: false), findsNothing);
    expect(find.textContaining('Nothing to show in Just'), findsNothing);
    expect(_rail(_topMovies), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a server that cannot sort gets no ranked shelf and no ask, '
      'and the genre shelves stay', (tester) async {
    final (home, _, _) = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.ranks = false;
      },
    );

    for (final title in _all) {
      expect(find.text(title, skipOffstage: false), findsNothing);
    }
    expect(home.seerr.rankedAsks, isEmpty);
    expect(_rail('Drama movies'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('while a shelf is read it says Loading and shows blocks', (
    tester,
  ) async {
    final gate = Completer<void>();
    final (home, _, _) = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.gate = gate;
      },
    );

    expect(find.bySemanticsLabel('Loading $_topMovies'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Loading Just released series'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Loading Drama movies'), findsOneWidget);
    expect(find.text('Gem Film', skipOffstage: false), findsNothing);
    gate.complete();
    await _reread(tester);
    expect(find.bySemanticsLabel('Loading $_topMovies'), findsNothing);
    expect(_card('Gem Film'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a shelf waits for the library before it shows what it may '
      'not hold', (tester) async {
    final gate = Completer<void>();
    final (home, _, _) = await _open(
      tester,
      prepare: (movies, _) => movies.gate = gate,
    );

    expect(find.bySemanticsLabel('Loading $_topMovies'), findsOneWidget);
    expect(find.text('Owned Top', skipOffstage: false), findsNothing);
    expect(find.text('Gem Film', skipOffstage: false), findsNothing);
    expect(_card('Gem Show'), findsOneWidget);
    gate.complete();
    await _reread(tester);
    expect(_card('Gem Film'), findsOneWidget);
    expect(find.text('Owned Top', skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a shelf that cannot be read says so with its own Retry and '
      'leaves the others', (tester) async {
    final (home, _, _) = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.rankedPages[(_movie, DiscoveryOrder.topRated)] = const Err(
          Unreachable(),
        );
      },
    );

    expect(find.text('Could not read $_topMovies'), findsOneWidget);
    expect(find.text('Could not read $_topSeries'), findsNothing);
    expect(find.text('Could not read $_newMovies'), findsNothing);
    expect(_card('Gem Show'), findsOneWidget);
    expect(_card('Fresh Film'), findsOneWidget);
    expect(_card('Drama Pick'), findsOneWidget);
    final asked = home.seerr.rankedAsks.length;

    home.seerr.rankedPages[(_movie, DiscoveryOrder.topRated)] = tabPage([
      entry(101, 'Gem Film'),
    ]);
    await tester.tap(find.bySemanticsLabel('Retry $_topMovies'));
    await _reread(tester);

    expect(find.text('Could not read $_topMovies'), findsNothing);
    expect(_card('Gem Film'), findsOneWidget);
    expect(home.seerr.rankedAsks.length, asked + 1);
    await home.stop(tester);
  });

  testWidgets('a genre shelf that cannot be read says so with its own Retry', (
    tester,
  ) async {
    final (home, _, _) = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.browsed[18] = const Err(Unreachable());
      },
    );

    expect(find.text('Could not read Drama movies'), findsOneWidget);
    expect(_card('Comedy Pick'), findsOneWidget);
    home.seerr.browsed[18] = tabPage([entry(501, 'Drama Pick')]);
    await tester.tap(find.bySemanticsLabel('Retry Drama movies'));
    await _reread(tester);

    expect(find.text('Could not read Drama movies'), findsNothing);
    expect(_card('Drama Pick'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a pull to refresh reads every shelf again and, when a read '
      'fails, keeps the posters and stamps the shelf', (tester) async {
    final (home, _, _) = await _open(tester);
    expect(home.seerr.rankedAsks, hasLength(4));
    expect(home.seerr.browseAsks, hasLength(3));
    expect(find.byType(ReadStamp), findsNothing);

    await _refresh(tester);

    expect(home.seerr.rankedAsks, hasLength(8));
    expect(home.seerr.browseAsks, hasLength(6));
    expect(find.byType(ReadStamp), findsNothing);

    home.seerr.rankedPages[(_movie, DiscoveryOrder.topRated)] = const Err(
      Unreachable(),
    );
    home.seerr.browsed[18] = const Err(Unreachable());
    await _refresh(tester);

    expect(find.text('Could not read $_topMovies'), findsNothing);
    expect(_card('Gem Film'), findsOneWidget);
    expect(_card('Drama Pick'), findsOneWidget);
    expect(
      find.descendant(
        of: _rail(_topMovies),
        matching: find.byType(ReadStamp, skipOffstage: false),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _rail('Drama movies'),
        matching: find.byType(ReadStamp, skipOffstage: false),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _rail(_topSeries),
        matching: find.byType(ReadStamp, skipOffstage: false),
      ),
      findsNothing,
    );
    await home.stop(tester);
  });

  testWidgets('up to three genre shelves come from the genres the library '
      'holds most, then by name', (tester) async {
    final (home, _, _) = await _open(tester);

    expect(_rail('Drama movies'), findsOneWidget);
    expect(_rail('Comedy movies'), findsOneWidget);
    expect(_rail('Comedy series'), findsOneWidget);
    expect(_rail('Horror movies'), findsNothing);
    expect(_rail('Drama series'), findsNothing);
    expect(_rail('Crime series'), findsNothing);
    expect(_rail('War movies'), findsNothing);
    expect(home.seerr.browseAsks, unorderedEquals([18, 35, 35]));
    final tops = [
      for (final title in ['Drama movies', 'Comedy movies', 'Comedy series'])
        tester.getTopLeft(find.text(title)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(_names(tester, 'Drama movies'), ['Drama Pick']);
    await home.stop(tester);
  });

  testWidgets('genre shelves follow the most held genre across both '
      'libraries', (tester) async {
    final (home, _, _) = await _open(
      tester,
      prepare: (_, series) {
        final id = series.items.single.ref.instanceId;
        series.items = [
          show(id, 1, 'Held Show', tmdb: 202, tvdb: 5, genres: ['Crime']),
          show(id, 2, 'Held Two', tmdb: 203, tvdb: 6, genres: ['Crime']),
          show(id, 3, 'Held Three', tmdb: 204, tvdb: 7, genres: ['Crime']),
          show(id, 4, 'Held Four', tmdb: 205, tvdb: 8, genres: ['Drama']),
        ];
      },
    );

    expect(_rail('Crime series'), findsOneWidget);
    final crime = tester.getTopLeft(find.text('Crime series')).dy;
    expect(crime, lessThan(tester.getTopLeft(find.text('Drama movies')).dy));
    expect(_rail('Comedy movies'), findsOneWidget);
    expect(_rail('Drama series'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a genre shelf opens the facet page with See all', (
    tester,
  ) async {
    final (home, _, _) = await _open(tester);

    await tester.tap(find.bySemanticsLabel('See all Drama movies'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('item facet-movie-genre-18'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a ranked shelf has no See all, since no page ranks it', (
    tester,
  ) async {
    final (home, _, _) = await _open(tester);

    expect(find.bySemanticsLabel('See all $_topMovies'), findsNothing);
    expect(find.bySemanticsLabel('See all $_newSeries'), findsNothing);
    expect(find.bySemanticsLabel('See all Drama movies'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a poster opens its title page', (tester) async {
    final (home, _, _) = await _open(tester);

    await tester.tap(_card('Fresh Film'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('item title-301'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a recently released poster says when it came out', (
    tester,
  ) async {
    final (home, _, _) = await _open(tester);

    expect(
      find.descendant(
        of: _card('Fresh Film'),
        matching: find.textContaining('Movie'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _card('Fresh Film'),
        matching: find.textContaining('22'),
      ),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('a library with no genre, or none the server knows, has no '
      'genre shelf and nothing is asked of it', (tester) async {
    final (home, _, _) = await _open(tester, bare: true);

    expect(find.textContaining('A genre your library holds'), findsNothing);
    expect(home.seerr.browseAsks, isEmpty);
    expect(_rail(_topMovies), findsOneWidget);
    await home.stop(tester);

    final (other, _, _) = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr
          ..genreAnswers[_movie] = const Ok([_war])
          ..genreAnswers[_series] = const Ok([_war]);
      },
    );
    expect(other.seerr.browseAsks, isEmpty);
    expect(find.textContaining('A genre your library holds'), findsNothing);
    await other.stop(tester);
  });

  testWidgets('genres that cannot be read, or a library that cannot, leave '
      'no genre shelf', (tester) async {
    final (home, _, _) = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.genreAnswers[_movie] = const Err(Unreachable());
        seerr.genreAnswers[_series] = const Err(Unreachable());
      },
    );
    expect(home.seerr.browseAsks, isEmpty);
    expect(find.textContaining('A genre your library holds'), findsNothing);
    await home.stop(tester);

    final (down, _, _) = await _open(
      tester,
      prepare: (movies, series) {
        movies.failure = const Unreachable();
        series.failure = const Unreachable();
      },
    );
    expect(down.seerr.browseAsks, isEmpty);
    expect(find.textContaining('A genre your library holds'), findsNothing);
    expect(_card('Gem Film'), findsOneWidget);
    await down.stop(tester);
  });

  testWidgets('without a Radarr or Sonarr the ranked shelves still show and '
      'there is no genre shelf', (tester) async {
    final home = await TabHarness.start(
      tester,
      size: const Size(400, 6400),
      seed: _seed,
    );
    await home.pump(tester, now: _noon);

    for (final title in _all) {
      expect(_rail(title), findsOneWidget, reason: title);
    }
    expect(_card('Owned Top'), findsOneWidget);
    expect(home.seerr.browseAsks, isEmpty);
    await home.stop(tester);
  });

  testWidgets('shelves are read only when scrolled near', (tester) async {
    final (home, _, _) = await _open(tester, size: const Size(320, 640));

    expect(
      home.seerr.rankedAsks.where(
        (ask) => ask.$1 == _series && ask.$2 == DiscoveryOrder.justReleased,
      ),
      isEmpty,
    );
    expect(home.seerr.browseAsks, isEmpty);
    expect(find.text(_newSeries, skipOffstage: false), findsNothing);

    await tester.dragUntilVisible(
      find.text(_topMovies),
      _scrollable(),
      const Offset(0, -300),
    );
    await _reread(tester);

    expect(home.seerr.rankedAsks, isNotEmpty);
    expect(
      home.seerr.rankedAsks.where(
        (ask) => ask.$1 == _series && ask.$2 == DiscoveryOrder.justReleased,
      ),
      isEmpty,
    );
    expect(home.seerr.browseAsks, isEmpty);

    await tester.dragUntilVisible(
      find.text('Comedy series'),
      _scrollable(),
      const Offset(0, -300),
    );
    await _reread(tester);

    expect(home.seerr.rankedAsks, hasLength(4));
    expect(home.seerr.browseAsks, hasLength(3));
    await home.stop(tester);
  });

  testWidgets('with artwork off no picture is asked for and no network image '
      'is built', (tester) async {
    final counter = _CountingHttp();
    final previous = HttpOverrides.current;
    HttpOverrides.global = counter;
    addTearDown(() => HttpOverrides.global = previous);
    final spy = ArtworkSpy();
    final (home, _, _) = await _open(tester, spy: spy, artwork: false);

    expect(_card('Gem Film'), findsOneWidget);
    expect(spy.served, isEmpty);
    expect(counter.clients, 0);
    expect(
      find.byWidgetPredicate(_networkImage, skipOffstage: false),
      findsNothing,
    );
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    expect(
      find.descendant(
        of: _card('Gem Film'),
        matching: find.byType(ArtworkPlaceholder),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _card('Gem Film'), matching: find.text('9.1')),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('with artwork on the shelf asks for the poster', (tester) async {
    final spy = ArtworkSpy();
    final (home, _, _) = await _open(tester, spy: spy);

    expect(spy.served, contains(Uri.parse('https://images.invalid/gem.jpg')));
    await tester.pump(const Duration(seconds: 11));
    await home.stop(tester);
  });

  testWidgets('the Retry and See all of a shelf are 48 dp targets', (
    tester,
  ) async {
    final (home, _, _) = await _open(
      tester,
      size: const Size(320, 6400),
      seed: (seerr) {
        _seed(seerr);
        seerr.rankedPages[(_movie, DiscoveryOrder.topRated)] = const Err(
          Unreachable(),
        );
      },
    );

    for (final finder in [
      find.bySemanticsLabel('Retry $_topMovies'),
      find.bySemanticsLabel('See all Drama movies'),
    ]) {
      final size = tester.getSize(finder);
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
    }
    await home.stop(tester);
  });

  for (final scale in [1.0, 1.5, 2.0, 3.0]) {
    for (final mode in ['light', 'dark', 'true black']) {
      testWidgets('320 dp at ${scale * 100}% text in $mode fits and is '
          'accessible', (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = mode == 'light'
            ? Brightness.light
            : Brightness.dark;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final semantics = tester.ensureSemantics();
        final (home, _, _) = await _open(
          tester,
          size: const Size(320, 640),
          textScale: scale,
          trueBlack: mode == 'true black',
          seed: (seerr) {
            _seed(seerr);
            seerr.rankedPages[(_movie, DiscoveryOrder.topRated)] = const Err(
              Unreachable(),
            );
          },
        );

        expect(tester.takeException(), isNull);
        await tester.dragUntilVisible(
          find.text('Could not read $_topMovies'),
          _scrollable(),
          const Offset(0, -200),
        );
        expectTextFits(find.text('Could not read $_topMovies'));
        expectTextFits(find.text(_topMovies));
        for (final title in [
          _topSeries,
          _newMovies,
          _newSeries,
          'Drama movies',
          'Comedy movies',
          'Comedy series',
        ]) {
          await tester.dragUntilVisible(
            find.text(title),
            _scrollable(),
            const Offset(0, -200),
          );
          await _reread(tester);
          expectTextFits(
            find.descendant(
              of: _rail(title),
              matching: find.byType(RichText, skipOffstage: false),
            ),
          );
        }
        tester.view.physicalSize = const Size(320, 24000);
        await _reread(tester);
        await expectAccessibleThroughout(
          tester,
          scrollable: _scrollable(),
          bothThemes: mode == 'light',
          pages: 150,
        );
        semantics.dispose();
        await home.stop(tester);
      });
    }
  }
}
