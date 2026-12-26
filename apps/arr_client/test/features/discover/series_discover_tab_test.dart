library;

import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:arr_client/app/navigation/destinations.dart';
import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:arr_client/features/discover/series_facet_page.dart';
import 'package:arr_client/features/onboarding/service_picker_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart';
import '../../text_fits.dart';
import '../home/support.dart' show ArtworkSpy;
import 'support.dart' show FakeSonarrLookup;
import 'tab_support.dart';

final _now = DateTime.utc(2026, 12, 24, 12);

Series _show(
  String instanceId,
  int id,
  String name, {
  SeriesStatus status = SeriesStatus.unknown,
  DateTime? added,
  DateTime? next,
  DateTime? last,
  List<String> genres = const [],
  String? network,
  int? year,
  bool poster = false,
  ItemState state = ItemState.downloaded,
}) => Series(
  ref: ItemRef(instanceId: instanceId, kind: MediaKind.series, remoteId: id),
  title: name,
  sortTitle: name.toLowerCase(),
  monitored: true,
  state: state,
  year: year,
  addedAt: added,
  status: status,
  nextAiring: next,
  lastAired: last,
  genres: genres,
  network: network,
  images: [
    if (poster)
      MediaImage(
        type: MediaImageType.poster,
        remoteUrl: Uri.parse('https://images.invalid/$id.jpg'),
      ),
  ],
);

List<Series> _library(String id) => [
  _show(
    id,
    1,
    'Newest Show',
    status: SeriesStatus.continuing,
    added: DateTime.utc(2026, 12, 20),
    next: DateTime.utc(2026, 12, 30),
    genres: ['Drama', 'Crime'],
    network: 'HBO',
    year: 2025,
  ),
  _show(
    id,
    2,
    'Older Show',
    status: SeriesStatus.ended,
    added: DateTime.utc(2026, 1, 2),
    last: DateTime.utc(2024, 5, 5),
    genres: ['drama'],
    network: 'hbo',
    year: 2019,
  ),
  _show(
    id,
    3,
    'Stale Airing',
    status: SeriesStatus.continuing,
    added: DateTime.utc(2026, 6, 1),
    next: DateTime.utc(2026, 12, 1),
    genres: ['Comedy'],
    network: 'BBC',
  ),
];

class _RadarrLookup extends FakeSonarrLookup implements ImportListMovies {
  _RadarrLookup() {
    kinds = const {MediaKind.movie};
  }

  @override
  ServiceResult<ImportListMovieShelf> importListMovies() async =>
      const Ok(ImportListMovieShelf(movies: [], inLibrary: 0));
}

class _PlainRadarr extends FakeModule {
  _PlainRadarr(this.films, {this.lists = false})
    : super(
        'radarr',
        offers: const {CapabilityKind.library, CapabilityKind.lookup},
        category: ModuleCategory.movies,
        itemKind: MediaKind.movie,
      );

  final FakeLibrary films;

  final bool lists;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LookupProvider) =>
        lists
            ? _RadarrLookup()
            : (FakeSonarrLookup()..kinds = const {MediaKind.movie}),
      const (LibraryProvider) => films,
      _ => null,
    };
    return found as T?;
  }
}

class _Sonarr extends FakeModule {
  _Sonarr(this.shows)
    : super(
        'sonarr',
        offers: const {CapabilityKind.library, CapabilityKind.lookup},
        category: ModuleCategory.series,
        itemKind: MediaKind.series,
      );

  final FakeLibrary shows;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LookupProvider) =>
        FakeSonarrLookup()..kinds = const {MediaKind.series},
      const (LibraryProvider) => shows,
      _ => null,
    };
    return found as T?;
  }
}

class _Opened {
  _Opened(this.home, this.library, this.id);

  final TabHarness home;

  final FakeLibrary library;

  final String id;
}

Future<_Opened> _open(
  WidgetTester tester, {
  bool withSeerr = false,
  bool withRadarr = false,
  bool radarrLists = false,
  Size size = const Size(400, 3000),
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  List<Override> overrides = const [],
  void Function(FakeLibrary library, String id)? seed,
}) async {
  final library = FakeLibrary(itemKind: MediaKind.series);
  final films = FakeLibrary(itemKind: MediaKind.movie);
  final radarr = _PlainRadarr(films, lists: radarrLists);
  final sonarr = _Sonarr(library);
  final home = await TabHarness.start(
    tester,
    size: size,
    extra: [sonarr, if (withRadarr) radarr],
  );
  final id = await home.app.add(sonarr, 'Shows');
  if (!withSeerr) {
    await home.app.services.profiles.deleteInstance(home.instanceId);
  }
  if (withRadarr) await home.app.add(radarr, 'Films');
  if (seed != null) {
    seed(library, id);
  } else {
    library.items = _library(id);
  }
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    now: _now,
    overrides: overrides,
  );
  return _Opened(home, library, id);
}

Finder _destination(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Navigation _navigation(_Opened opened) =>
    Navigation.of(opened.home.app.services.registry.scope);

Finder _scrollView() => find
    .descendant(
      of: find.byType(DiscoverBrowse),
      matching: find.byType(CustomScrollView),
    )
    .first;

Finder _scrollable() =>
    find.descendant(of: _scrollView(), matching: find.byType(Scrollable)).first;

List<String> _pageTitles(WidgetTester tester) => [
  for (final card in tester.widgetList<PosterCard>(
    find.descendant(
      of: find.byType(SeriesFacetPage),
      matching: find.byType(PosterCard),
    ),
  ))
    card.title,
];

Future<void> _pull(WidgetTester tester) async {
  await tester.drag(
    find.text('Want trending shows and movies too?'),
    const Offset(0, 2800),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: _scrollable(),
    maxScrolls: 40,
  );
  await tester.pump();
}

bool _isSelected(WidgetTester tester, String label) =>
    tester
        .getSemantics(find.text(label))
        .getSemanticsData()
        .flagsCollection
        .isSelected ==
    Tristate.isTrue;

void main() {
  testWidgets('a Sonarr with no Seerr gets a Discover tab of rails from its '
      'library', (tester) async {
    final opened = await _open(tester);

    expect(_navigation(opened).discoverTabs, [DiscoverTab.browse]);
    expect(_destination('Discover'), findsOneWidget);
    expect(find.byType(DiscoverBrowse), findsOneWidget);
    expect(find.text('Recently added'), findsOneWidget);
    expect(find.text('Returning soon'), findsOneWidget);
    expect(find.text('Ended series'), findsOneWidget);
    expect(find.text('By genre'), findsOneWidget);
    expect(find.text('By network'), findsOneWidget);
    expect(find.text('From your library'), findsWidgets);
    expect(find.byIcon(Icons.explore_off_outlined), findsNothing);
    expect(find.textContaining('needs a Seerr'), findsNothing);
    expect(find.textContaining('Recommended'), findsNothing);
    await opened.home.stop(tester);
  });

  testWidgets('the rails hold the right series in the right order', (
    tester,
  ) async {
    final opened = await _open(tester);

    final recent = find.ancestor(
      of: find.text('Recently added'),
      matching: find.byType(PosterRail),
    );
    final recentTitles = [
      for (final card in tester.widgetList<PosterCard>(
        find.descendant(of: recent, matching: find.byType(PosterCard)),
      ))
        card.title,
    ];
    expect(recentTitles, ['Newest Show', 'Stale Airing', 'Older Show']);

    final returning = find.ancestor(
      of: find.text('Returning soon'),
      matching: find.byType(PosterRail),
    );
    final returningTitles = [
      for (final card in tester.widgetList<PosterCard>(
        find.descendant(of: returning, matching: find.byType(PosterCard)),
      ))
        card.title,
    ];
    expect(returningTitles, ['Newest Show']);

    final ended = find.ancestor(
      of: find.text('Ended series'),
      matching: find.byType(PosterRail),
    );
    final endedTitles = [
      for (final card in tester.widgetList<PosterCard>(
        find.descendant(of: ended, matching: find.byType(PosterCard)),
      ))
        card.title,
    ];
    expect(endedTitles, ['Older Show']);
    await opened.home.stop(tester);
  });

  testWidgets('each poster carries a state chip with words', (tester) async {
    final opened = await _open(
      tester,
      seed: (library, id) => library.items = [
        _show(
          id,
          1,
          'Missing One',
          added: DateTime.utc(2026, 12, 1),
          state: ItemState.missing,
        ),
      ],
    );

    final card = tester.widget<PosterCard>(find.byType(PosterCard).first);
    expect(card.chip, isNotNull);
    expect(card.chip!.label, isNotEmpty);
    expect(find.text(card.chip!.label), findsWidgets);
    await opened.home.stop(tester);
  });

  testWidgets('empty rails are left out and only what the library has is '
      'shown', (tester) async {
    final opened = await _open(
      tester,
      seed: (library, id) => library.items = [
        _show(id, 1, 'Plain Show', added: DateTime.utc(2026, 12, 1)),
      ],
    );

    expect(find.text('Recently added'), findsOneWidget);
    expect(find.text('Returning soon'), findsNothing);
    expect(find.text('Ended series'), findsNothing);
    expect(find.text('By genre'), findsNothing);
    expect(find.text('By network'), findsNothing);
    await opened.home.stop(tester);
  });

  testWidgets('a library with no added dates has no Recently added rail', (
    tester,
  ) async {
    final opened = await _open(
      tester,
      seed: (library, id) =>
          library.items = [_show(id, 1, 'Undated', status: SeriesStatus.ended)],
    );

    expect(find.text('Recently added'), findsNothing);
    expect(find.text('Ended series'), findsOneWidget);
    await opened.home.stop(tester);
  });

  testWidgets('the invitation names what Seerr adds and Add Seerr opens the '
      'service picker', (tester) async {
    final opened = await _open(tester);

    expect(find.text('Want trending shows and movies too?'), findsOneWidget);
    expect(
      find.textContaining('trending, popular and coming soon'),
      findsOneWidget,
    );
    expect(find.text('Search for a movie or series'), findsOneWidget);
    await tester.tap(find.text('Add Seerr'));
    await tester.pumpAndSettle();

    expect(find.byType(ServicePickerScreen), findsOneWidget);
    await opened.home.stop(tester);
  });

  testWidgets('with Seerr the tab is unchanged: no invitation and no library '
      'rails', (tester) async {
    final opened = await _open(tester, withSeerr: true);

    expect(find.text('Want trending shows and movies too?'), findsNothing);
    expect(find.text('Add Seerr'), findsNothing);
    expect(find.text('Recently added'), findsNothing);
    expect(find.text('Returning soon'), findsNothing);
    expect(find.text('By genre'), findsNothing);
    expect(find.text('Search for a movie or series'), findsOneWidget);
    await opened.home.stop(tester);
  });

  testWidgets('a Radarr without import lists adds no Discover tab', (
    tester,
  ) async {
    final library = FakeLibrary(itemKind: MediaKind.movie);
    final radarr = _PlainRadarr(library);
    final home = await TabHarness.start(tester, extra: [radarr]);
    await home.app.services.profiles.deleteInstance(home.instanceId);
    await home.app.add(radarr, 'Films');
    await home.pump(tester);

    expect(
      Navigation.of(home.app.services.registry.scope).discoverTabs,
      isEmpty,
    );
    expect(_destination('Discover'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a Sonarr beside a Radarr without import lists shows only the '
      'series rails and no choice', (tester) async {
    final opened = await _open(tester, withRadarr: true);

    expect(
      find.byWidgetPredicate((widget) => widget is SegmentedButton),
      findsNothing,
    );
    expect(find.text('Movies'), findsNothing);
    expect(find.text('Recently added'), findsOneWidget);
    await opened.home.stop(tester);
  });

  testWidgets('a Sonarr beside a Radarr with import lists offers a Movies and '
      'Series choice that opens on Movies', (tester) async {
    final semantics = tester.ensureSemantics();
    final opened = await _open(tester, withRadarr: true, radarrLists: true);

    expect(find.text('Movies'), findsOneWidget);
    expect(find.text('Series'), findsOneWidget);
    expect(_isSelected(tester, 'Movies'), isTrue);
    expect(_isSelected(tester, 'Series'), isFalse);
    expect(find.text('Recently added'), findsNothing);

    await tester.tap(find.text('Series'));
    await tester.pumpAndSettle();

    expect(_isSelected(tester, 'Series'), isTrue);
    expect(_isSelected(tester, 'Movies'), isFalse);
    expect(find.text('Recently added'), findsOneWidget);
    expect(find.text('From your import lists'), findsNothing);

    await tester.tap(find.text('Movies'));
    await tester.pumpAndSettle();
    expect(find.text('From your import lists'), findsOneWidget);
    expect(find.text('Recently added'), findsNothing);
    semantics.dispose();
    await opened.home.stop(tester);
  });

  testWidgets('a genre tile opens the library series of that genre only', (
    tester,
  ) async {
    final opened = await _open(tester);

    await _reveal(tester, find.text('Drama'));
    await tester.tap(find.text('Drama'));
    await tester.pumpAndSettle();

    expect(find.byType(SeriesFacetPage), findsOneWidget);
    expect(find.text('2 series in your library'), findsOneWidget);
    expect(_pageTitles(tester), ['Newest Show', 'Older Show']);
    await opened.home.stop(tester);
  });

  testWidgets('a network tile opens the library series of that network '
      'only', (tester) async {
    final opened = await _open(tester);

    await _reveal(tester, find.text('BBC'));
    await tester.tap(find.text('BBC'));
    await tester.pumpAndSettle();

    expect(find.byType(SeriesFacetPage), findsOneWidget);
    expect(find.text('1 series in your library'), findsOneWidget);
    expect(_pageTitles(tester), ['Stale Airing']);
    await opened.home.stop(tester);
  });

  testWidgets('the back button of a facet page returns to the tab', (
    tester,
  ) async {
    final opened = await _open(tester);

    await _reveal(tester, find.text('Drama'));
    await tester.tap(find.text('Drama'));
    await tester.pumpAndSettle();
    expect(find.byType(SeriesFacetPage), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.byType(SeriesFacetPage), findsNothing);
    expect(find.byType(DiscoverBrowse), findsOneWidget);
    expect(find.text('Recently added'), findsOneWidget);
    await opened.home.stop(tester);
  });

  testWidgets('an unknown facet kind in the address falls back to genre', (
    tester,
  ) async {
    final opened = await _open(tester);

    opened.home.router.go(
      serviceDiscoverFacetLocation(opened.id, 'bogus', 'Drama'),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SeriesFacetPage), findsOneWidget);
    expect(_pageTitles(tester), ['Newest Show', 'Older Show']);
    await opened.home.stop(tester);
  });

  testWidgets('a facet page for a genre nobody has says so', (tester) async {
    final opened = await _open(tester);

    opened.home.router.go(
      serviceDiscoverFacetLocation(opened.id, 'genre', 'Western'),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SeriesFacetPage), findsOneWidget);
    expect(find.textContaining('No series in your library'), findsOneWidget);
    expect(find.byType(PosterCard), findsNothing);
    await opened.home.stop(tester);
  });

  testWidgets('a facet page that cannot read the library says so with Retry '
      'that reads again', (tester) async {
    final opened = await _open(tester);
    opened.library.failure = const Unreachable();
    await _pull(tester);

    opened.home.router.go(
      serviceDiscoverFacetLocation(opened.id, 'genre', 'Drama'),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your series could not be read.'), findsOneWidget);
    expect(_pageTitles(tester), isEmpty);
    opened.library.failure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(_pageTitles(tester), ['Newest Show', 'Older Show']);
    await opened.home.stop(tester);
  });

  testWidgets('a facet page on a saved list shows the stamp and Retry', (
    tester,
  ) async {
    final opened = await _open(tester);
    opened.library
      ..failure = const Unreachable()
      ..cached = Cached(_library(opened.id), fetchedAt: _now);
    await _pull(tester);

    opened.home.router.go(
      serviceDiscoverFacetLocation(opened.id, 'network', 'BBC'),
    );
    await tester.pumpAndSettle();

    expect(_pageTitles(tester), ['Stale Airing']);
    expect(find.byType(ReadStamp), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    await opened.home.stop(tester);
  });

  testWidgets('a poster opens the series', (tester) async {
    final opened = await _open(tester);

    await tester.tap(find.byType(PosterCard).first);
    await tester.pumpAndSettle();

    expect(find.byType(DiscoverBrowse), findsNothing);
    await opened.home.stop(tester);
  });

  testWidgets('a library that cannot be read says so with Retry that reads '
      'again', (tester) async {
    final opened = await _open(tester);
    opened.library.failure = const Unreachable();
    await _pull(tester);

    expect(find.text('Retry'), findsOneWidget);
    expect(find.byType(PosterCard), findsNothing);
    expect(find.text('Want trending shows and movies too?'), findsOneWidget);

    opened.library.failure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Recently added'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    await opened.home.stop(tester);
  });

  testWidgets('a saved list is shown with a Read at stamp and says so', (
    tester,
  ) async {
    final opened = await _open(
      tester,
      seed: (library, id) {
        library.failure = const Unreachable();
        library.cached = Cached(_library(id), fetchedAt: _now);
      },
    );

    expect(find.byType(ReadStamp), findsOneWidget);
    expect(find.textContaining('could not be read again'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Recently added'), findsOneWidget);
    await opened.home.stop(tester);
  });

  testWidgets('an empty library says so', (tester) async {
    final opened = await _open(
      tester,
      seed: (library, id) => library.items = [],
    );

    expect(find.textContaining('library is empty'), findsOneWidget);
    expect(find.text('Recently added'), findsNothing);
    await opened.home.stop(tester);
  });

  testWidgets('while the library is read the heading stays with a '
      'placeholder', (tester) async {
    final gate = Completer<void>();
    final opened = await _open(
      tester,
      seed: (library, id) {
        library.items = _library(id);
        library.gate = gate;
      },
    );

    expect(find.byType(PosterCard), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Loading')), findsWidgets);
    expect(find.text('Want trending shows and movies too?'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(PosterCard), findsWidgets);
    await opened.home.stop(tester);
  });

  testWidgets('pulling down reads the library again', (tester) async {
    final opened = await _open(tester);
    final before = opened.library.listed;

    await _pull(tester);

    expect(opened.library.listed, greaterThan(before));
    await opened.home.stop(tester);
  });

  testWidgets('with artwork off no image is asked for and none is built', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final opened = await _open(
      tester,
      artwork: false,
      overrides: [spy.override],
      seed: (library, id) => library.items = [
        _show(
          id,
          1,
          'Pictured',
          added: DateTime.utc(2026, 12, 1),
          poster: true,
        ),
      ],
    );

    expect(find.byType(PosterCard), findsOneWidget);
    expect(spy.served, isEmpty);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    await opened.home.stop(tester);
  });

  testWidgets('with artwork on the loader is asked for the poster', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final opened = await _open(
      tester,
      overrides: [spy.override],
      seed: (library, id) => library.items = [
        _show(
          id,
          1,
          'Pictured',
          added: DateTime.utc(2026, 12, 1),
          poster: true,
        ),
      ],
    );

    expect(spy.served, contains(Uri.parse('https://images.invalid/1.jpg')));
    await tester.pump(const Duration(seconds: 11));
    await opened.home.stop(tester);
  });

  testWidgets('a long library builds only the cards near the screen', (
    tester,
  ) async {
    final opened = await _open(
      tester,
      size: const Size(320, 640),
      seed: (library, id) => library.items = [
        for (var n = 0; n < 60; n++)
          _show(
            id,
            n,
            'Long Show $n',
            added: DateTime.utc(2026, 1, 1).add(Duration(days: n)),
          ),
      ],
    );

    final built = find.byType(PosterCard, skipOffstage: false);
    expect(built, findsWidgets);
    expect(built.evaluate().length, lessThan(15));
    expect(find.text('Long Show 39', skipOffstage: false), findsNothing);
    await opened.home.stop(tester);
  });

  testWidgets('the first screen at 320 x 640 holds the search row and the '
      'whole invitation', (tester) async {
    final opened = await _open(tester, size: const Size(320, 640));
    final search = tester.getRect(find.text('Search for a movie or series'));
    final button = tester.getRect(
      find.widgetWithText(FilledButton, 'Add Seerr'),
    );
    expect(search.top, greaterThanOrEqualTo(0));
    expect(button.bottom, lessThanOrEqualTo(640));
    expect(button.height, greaterThanOrEqualTo(48));
    expect(button.width, greaterThanOrEqualTo(48));
    await opened.home.stop(tester);
  });

  for (final scale in [2.0, 3.0]) {
    testWidgets('at ${scale * 100}% text the search row is on the first '
        'screen and the invitation button is reachable at 48 dp', (
      tester,
    ) async {
      final opened = await _open(
        tester,
        size: const Size(320, 640),
        textScale: scale,
      );

      final search = tester.getRect(find.text('Search for a movie or series'));
      expect(search.top, greaterThanOrEqualTo(0));
      expect(search.bottom, lessThanOrEqualTo(640));
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Add Seerr'),
      );
      await tester.pump();
      final button = tester.getRect(
        find.widgetWithText(FilledButton, 'Add Seerr'),
      );
      expect(button.top, greaterThanOrEqualTo(0));
      expect(button.bottom, lessThanOrEqualTo(640));
      expect(button.height, greaterThanOrEqualTo(48));
      await opened.home.stop(tester);
    });
  }

  testWidgets('the invitation is one group with the button as its action', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final opened = await _open(tester);

    expect(find.bySemanticsLabel('Add Seerr'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Want trending shows and movies too?')),
      matchesSemantics(
        label: 'Want trending shows and movies too?',
        isHeader: true,
      ),
    );
    semantics.dispose();
    await opened.home.stop(tester);
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('the tab fits 320 dp from 100% to 300% text and is '
        'accessible, $name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final semantics = tester.ensureSemantics();
      final opened = await _open(
        tester,
        size: const Size(320, 640),
        trueBlack: black,
      );

      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        await opened.home.pump(
          tester,
          textScale: scale,
          trueBlack: black,
          now: _now,
        );

        expect(tester.takeException(), isNull);
        tester.state<ScrollableState>(_scrollable()).position.jumpTo(0);
        await tester.pump();
        expectTextFits(find.text('Search for a movie or series'));
        expectTextFits(find.text('Want trending shows and movies too?'));
        expectTextFits(find.textContaining('trending, popular and coming'));
        await tester.ensureVisible(
          find.widgetWithText(FilledButton, 'Add Seerr'),
        );
        await tester.pump();
        final button = tester.getRect(
          find.widgetWithText(FilledButton, 'Add Seerr'),
        );
        expect(button.height, greaterThanOrEqualTo(48));
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await opened.home.stop(tester);
    });
  }
}
