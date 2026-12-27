library;

import 'dart:async';
import 'dart:io' show HttpClient, HttpOverrides, SecurityContext;

import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/discover/collection_shelf_data.dart';
import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:arr_client/features/discover/discover_rails_data.dart'
    show discoverRailStale;
import 'package:arr_client/features/search/add/add_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart' show FakeModule, settle;
import '../../text_fits.dart';
import '../home/support.dart' show ArtworkSpy;
import 'support.dart' show FakeSonarrLookup, film;
import 'tab_support.dart';

const _heading = 'Finish the collection';

class _GapLibrary extends FakeLibrary implements MovieCollectionGaps {
  Result<List<CollectionGap>, ServiceFailure> answer = const Ok([]);
  var reads = 0;
  Completer<void>? readGate;
  final queuedGates = <Completer<void>>[];
  Object? throws;

  @override
  ServiceResult<List<CollectionGap>> unfinishedCollections() async {
    reads++;
    final mine = answer;
    final thrown = throws;
    if (thrown != null) throw thrown;
    if (queuedGates.isNotEmpty) await queuedGates.removeAt(0).future;
    await readGate?.future;
    return mine;
  }
}

class _Radarr extends FakeSonarrLookup implements ImportListMovies {
  _Radarr() {
    kinds = const {MediaKind.movie};
  }

  List<AddCandidate> movies = const [];

  @override
  ServiceResult<ImportListMovieShelf> importListMovies() async =>
      Ok(ImportListMovieShelf(movies: movies, inLibrary: 0));
}

CollectionGap _gap(
  String collection,
  int held,
  int total, {
  int? tmdb,
  String? title,
  int? year = 2010,
  MovieStatus status = MovieStatus.released,
  bool poster = false,
}) {
  final id = tmdb ?? collection.hashCode.abs() % 100000;
  return CollectionGap(
    collectionTmdbId: id,
    collectionTitle: collection,
    held: held,
    total: total,
    next: CollectionGapMovie(
      tmdbId: id + 1,
      title: title ?? '$collection Next',
      year: year,
      status: status,
      images: [
        if (poster)
          MediaImage(
            type: MediaImageType.poster,
            remoteUrl: Uri.parse('https://images.invalid/${id + 1}.jpg'),
          ),
      ],
    ),
  );
}

Result<List<CollectionGap>, ServiceFailure> _ok(List<CollectionGap> gaps) =>
    Ok(gaps);

var _now = DateTime(2026, 12, 27, 12);

class _RadarrModule extends FakeModule {
  _RadarrModule(this.films, this.lookup)
    : super(
        'radarr',
        offers: const {CapabilityKind.library, CapabilityKind.lookup},
        category: ModuleCategory.movies,
        itemKind: MediaKind.movie,
      );

  final FakeLibrary films;
  final FakeSonarrLookup lookup;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LookupProvider) => lookup,
      const (LibraryProvider) => films,
      _ => null,
    };
    return found as T?;
  }
}

Future<TabHarness> _radarr(
  WidgetTester tester,
  FakeLibrary library, {
  _Radarr? lookup,
  Size size = const Size(400, 1400),
}) async {
  final module = _RadarrModule(library, lookup ?? _Radarr());
  final home = await TabHarness.start(tester, size: size, extra: [module]);
  await home.app.services.profiles.deleteInstance(home.instanceId);
  await home.app.add(module, 'Films');
  return home;
}

Future<void> _pumpRadarr(
  WidgetTester tester,
  TabHarness home, {
  double textScale = 1,
  bool trueBlack = false,
  ArtworkSpy? spy,
}) {
  _now = DateTime(2026, 12, 27, 12);
  return home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    overrides: [clockProvider.overrideWithValue(() => _now), ?spy?.override],
  );
}

Future<(TabHarness, _GapLibrary)> _seerr(
  WidgetTester tester, {
  List<CollectionGap> gaps = const [],
  Size size = const Size(400, 3200),
  bool trueBlack = false,
  bool artwork = true,
  ArtworkSpy? spy,
  void Function(_GapLibrary library)? prepare,
  bool because = false,
}) async {
  final library = _GapLibrary()..answer = _ok(gaps);
  final home = await TabHarness.start(
    tester,
    size: size,
    seed: (seerr) {
      seerr.pages[DiscoveryCategory.trending] = tabPage([
        entry(1, 'Trending Film'),
      ]);
      if (because) {
        seerr.related_[5] = tabPage([entry(20, 'Kin Film')]);
      }
    },
    libraries: [
      (name: 'Radarr', category: ModuleCategory.movies, library: library),
    ],
  );
  library.items = [
    film(home.libraryIds['Radarr']!, 1, 'Owned', tmdb: 5, year: 2001),
  ];
  prepare?.call(library);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    now: _now,
    trueBlack: trueBlack,
    overrides: [?spy?.override],
  );
  return (home, library);
}

Finder _card(String title) => find
    .ancestor(
      of: find.text(title, skipOffstage: false),
      matching: find.byType(PosterCard, skipOffstage: false),
    )
    .first;

Finder _shelf() =>
    find.ancestor(of: find.text(_heading), matching: find.byType(PosterRail));

List<String> _titles(WidgetTester tester) => [
  for (final card in tester.widgetList<PosterCard>(
    find.descendant(of: _shelf(), matching: find.byType(PosterCard)),
  ))
    card.title,
];

Finder _scroll() => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

_CountingHttp _countHttp() {
  final counter = _CountingHttp();
  final previous = HttpOverrides.current;
  HttpOverrides.global = counter;
  addTearDown(() => HttpOverrides.global = previous);
  return counter;
}

int _realPictures(WidgetTester tester) {
  var found = 0;
  for (final element in find.byType(Image, skipOffstage: false).evaluate()) {
    var provider = (element.widget as Image).image;
    while (provider is ResizeImage) {
      provider = provider.imageProvider;
    }
    if (provider is! AssetImage && provider is! MemoryImage) found++;
  }
  return found;
}

void main() {
  group('how old the shelf is', () {
    final read = DateTime(2026, 12, 27, 12);

    test('a fresh read is not stale', () {
      final shelf = CollectionShelf(gaps: const [], readAt: read);

      expect(shelf.staleSince(read.add(const Duration(minutes: 5))), isNull);
      expect(shelf.staleSince(read.add(discoverRailStale)), isNull);
    });

    test(
      'a read older than the rails stay fresh is stale since it was read',
      () {
        final shelf = CollectionShelf(gaps: const [], readAt: read);

        expect(
          shelf.staleSince(
            read.add(discoverRailStale + const Duration(seconds: 1)),
          ),
          read,
        );
      },
    );

    test('a failed later read makes the shelf stale at once', () {
      final shelf = CollectionShelf(
        gaps: const [],
        readAt: read,
      ).failed(const Unreachable());

      expect(shelf.staleSince(read), read);
    });

    test('a shelf never read has no age', () {
      expect(const CollectionShelf(reading: true).staleSince(read), isNull);
      expect(
        const CollectionShelf().failed(const Unreachable()).staleSince(read),
        isNull,
      );
    });
  });

  testWidgets('the Radarr tab leads with posters of the next film of each '
      'part-held collection, the fullest first', (tester) async {
    final library = _GapLibrary()
      ..answer = _ok([
        _gap('Alien', 3, 5, title: 'Alien 4'),
        _gap('Bond', 2, 25, title: 'Dr. No'),
      ]);
    final home = await _radarr(tester, library);
    await _pumpRadarr(tester, home);

    expect(find.text(_heading), findsOneWidget);
    expect(
      find.text('The next film of a series you already have part of.'),
      findsOneWidget,
    );
    expect(_titles(tester), ['Alien 4', 'Dr. No']);
    expect(
      find.textContaining('part of Alien collection, 3 of 5 held'),
      findsOneWidget,
    );
    expect(
      find.textContaining('part of Bond collection, 2 of 25 held'),
      findsOneWidget,
    );
    expect(library.reads, 1);
    await home.stop(tester);
  });

  testWidgets('a poster is read as its title, year and collection count', (
    tester,
  ) async {
    final library = _GapLibrary()
      ..answer = _ok([
        _gap('Alien', 3, 5, title: 'Alien 4', year: 1997),
        _gap('Bare', 1, 2, title: 'No Year', year: null),
      ]);
    final home = await _radarr(tester, library);
    await _pumpRadarr(tester, home);

    expect(
      find.bySemanticsLabel(
        RegExp(r'^Alien 4.*1997, part of Alien collection, 3 of 5 held'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(r'^No Year.*Part of Bare collection, 1 of 2 held'),
      ),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('a movie that is not out yet says so and shows its year, never '
      'a date', (tester) async {
    final library = _GapLibrary()
      ..answer = _ok([
        _gap(
          'Alien',
          3,
          5,
          title: 'Soon',
          year: 2027,
          status: MovieStatus.announced,
        ),
        _gap(
          'Bond',
          2,
          3,
          title: 'Planned',
          year: null,
          status: MovieStatus.tba,
        ),
        _gap('Dune', 1, 3, title: 'On Now', status: MovieStatus.inCinemas),
        _gap('Rocky', 1, 4, title: 'Out Now'),
      ]);
    final home = await _radarr(tester, library);
    await _pumpRadarr(tester, home);

    expect(
      find.descendant(
        of: _card('Soon'),
        matching: find.text('Not released yet'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _card('Soon'),
        matching: find.textContaining('2027, part of Alien'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _card('Planned'),
        matching: find.text('Not released yet'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _card('On Now'), matching: find.text('In cinemas')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _card('Out Now'), matching: find.byType(Icon)),
      findsNothing,
    );
    expect(find.text('Not released yet'), findsNWidgets(2));
    await home.stop(tester);
  });

  testWidgets('while the collections are read the rail says Loading and shows '
      'blocks, not posters', (tester) async {
    final gate = Completer<void>();
    final library = _GapLibrary()
      ..readGate = gate
      ..answer = _ok([_gap('Alien', 3, 5, title: 'Alien 4')]);
    final home = await _radarr(tester, library);
    await _pumpRadarr(tester, home);

    expect(find.bySemanticsLabel('Loading $_heading'), findsOneWidget);
    expect(find.text('Alien 4', skipOffstage: false), findsNothing);
    gate.complete();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.bySemanticsLabel('Loading $_heading'), findsNothing);
    expect(_titles(tester), ['Alien 4']);
    await home.stop(tester);
  });

  testWidgets('a read that failed says so quietly and Retry reads again', (
    tester,
  ) async {
    final library = _GapLibrary()..answer = const Err(Unreachable());
    final home = await _radarr(tester, library);
    await _pumpRadarr(tester, home);

    expect(find.text('Could not read $_heading'), findsOneWidget);
    expect(find.byType(PosterCard), findsNothing);
    library.answer = _ok([_gap('Alien', 3, 5, title: 'Alien 4')]);
    await tester.tap(find.bySemanticsLabel('Retry $_heading'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Could not read $_heading'), findsNothing);
    expect(_titles(tester), ['Alien 4']);
    expect(library.reads, 2);
    await home.stop(tester);
  });

  testWidgets('when no collection is part held the rail is not there and '
      'invites nothing', (tester) async {
    final library = _GapLibrary();
    final home = await _radarr(tester, library);
    await _pumpRadarr(tester, home);

    expect(library.reads, 1);
    expect(find.text(_heading), findsNothing);
    expect(find.text('Could not read $_heading'), findsNothing);
    expect(find.bySemanticsLabel('Loading $_heading'), findsNothing);
    expect(find.textContaining('collection'), findsNothing);
    expect(find.byType(PosterCard), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a library that cannot list collections has no rail and no '
      'read', (tester) async {
    final home = await _radarr(tester, FakeLibrary());
    await _pumpRadarr(tester, home);

    expect(find.text(_heading), findsNothing);
    expect(find.text('Could not read $_heading'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('the read happens once and is kept; a pull to refresh reads '
      'again and a late failure keeps the posters, stamped', (tester) async {
    final library = _GapLibrary()
      ..answer = _ok([_gap('Alien', 3, 5, title: 'Alien 4')]);
    final home = await _radarr(tester, library);
    await _pumpRadarr(tester, home);
    expect(library.reads, 1);
    expect(find.byType(ReadStamp), findsNothing);

    library.answer = const Err(Unreachable());
    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await tester.pump();
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(library.reads, 2);
    expect(_titles(tester), ['Alien 4']);
    expect(find.text('Could not read $_heading'), findsNothing);
    expect(
      find.descendant(of: _shelf(), matching: find.byType(ReadStamp)),
      findsOneWidget,
    );

    library.answer = _ok([_gap('Bond', 2, 3, title: 'Dr. No')]);
    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await tester.pump();
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(library.reads, 3);
    expect(_titles(tester), ['Dr. No']);
    expect(find.byType(ReadStamp), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a rail that grew old is stamped and is read again on refresh', (
    tester,
  ) async {
    final library = _GapLibrary()
      ..answer = _ok([_gap('Alien', 3, 5, title: 'Alien 4')]);
    final home = await _radarr(tester, library);
    await _pumpRadarr(tester, home);
    expect(find.byType(ReadStamp), findsNothing);

    _now = _now.add(const Duration(minutes: 20));
    library.answer = _ok([_gap('Bond', 2, 3, title: 'Dr. No')]);
    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await tester.pump();
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(library.reads, 2);
    expect(_titles(tester), ['Dr. No']);
    expect(find.byType(ReadStamp), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a poster opens the add page for that movie and nothing is '
      'added', (tester) async {
    final library = _GapLibrary()
      ..answer = _ok([
        _gap(
          'Alien',
          3,
          5,
          title: 'Alien 4',
          tmdb: 10,
          year: 1997,
          status: MovieStatus.announced,
        ),
      ]);
    final lookup = _Radarr();
    final home = await _radarr(tester, library, lookup: lookup);
    await _pumpRadarr(tester, home);

    await tester.tap(_card('Alien 4'));
    await tester.pumpAndSettle();

    expect(find.byType(AddScreen), findsOneWidget);
    expect(find.text('Alien 4'), findsWidgets);
    expect(lookup.added, 0);
    final request = tester.widget<AddScreen>(find.byType(AddScreen)).request;
    expect(request.artworkInstanceId, isNotNull);
    final candidate = request.candidate;
    expect(candidate.kind, MediaKind.movie);
    expect(candidate.externalIds.tmdbId, 11);
    expect(candidate.title, 'Alien 4');
    expect(candidate.year, 1997);
    expect(candidate.facts.movieStatus, MovieStatus.announced);
    await home.stop(tester);
  });

  testWidgets('with artwork off no picture is requested and the tile keeps '
      'its title and caption', (tester) async {
    final counter = _countHttp();
    final spy = ArtworkSpy();
    final library = _GapLibrary()
      ..answer = _ok([_gap('Alien', 3, 5, title: 'Alien 4', poster: true)]);
    final home = await _radarr(tester, library);
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
    await _pumpRadarr(tester, home, spy: spy);

    expect(spy.served, isEmpty);
    expect(_realPictures(tester), 0);
    expect(counter.clients, 0);
    expect(
      find.descendant(
        of: _card('Alien 4'),
        matching: find.byType(ArtworkPlaceholder),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('3 of 5 held'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('with artwork on the poster of the movie is asked for', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final library = _GapLibrary()
      ..answer = _ok([
        _gap('Alien', 3, 5, title: 'Alien 4', tmdb: 10, poster: true),
      ]);
    final home = await _radarr(tester, library);
    await _pumpRadarr(tester, home, spy: spy);

    expect(spy.served, contains(Uri.parse('https://images.invalid/11.jpg')));
    expect(_realPictures(tester), greaterThan(0));
    await home.stop(tester);
  });

  for (final (name, black) in [
    ('light and dark', false),
    ('true black', true),
  ]) {
    for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets('the Radarr tab at 320 dp and ${scale * 100}% text in $name '
          'fits and is accessible', (tester) async {
        final library = _GapLibrary()
          ..answer = _ok([
            _gap(
              'The Lord of the Rings and the Hobbit Cinematic Universe',
              3,
              12,
              title: 'A Very Long Film Title That Must Wrap Over Lines',
              status: MovieStatus.announced,
            ),
          ]);
        final home = await _radarr(tester, library, size: const Size(320, 640));
        await _pumpRadarr(tester, home, textScale: scale, trueBlack: black);

        expect(tester.takeException(), isNull);
        expectTextFits(find.text(_heading));
        expectTextFits(find.textContaining('A Very Long Film Title'));
        await expectAccessibleThroughout(
          tester,
          scrollable: _scroll(),
          bothThemes: !black,
        );
        await home.stop(tester);
      });
    }
  }

  for (final (name, black) in [
    ('light and dark', false),
    ('true black', true),
  ]) {
    for (final scale in [2.0, 3.0]) {
      testWidgets('the failed rail at 320 dp and ${scale * 100}% text in '
          '$name fits and is accessible', (tester) async {
        final library = _GapLibrary()..answer = const Err(Unreachable());
        final home = await _radarr(tester, library, size: const Size(320, 640));
        await _pumpRadarr(tester, home, textScale: scale, trueBlack: black);

        expect(tester.takeException(), isNull);
        expectTextFits(find.text('Could not read $_heading'));
        expectTextFits(find.text(_heading));
        await expectAccessibleThroughout(
          tester,
          scrollable: _scroll(),
          bothThemes: !black,
        );
        await home.stop(tester);
      });

      testWidgets('the loading rail at 320 dp and ${scale * 100}% text in '
          '$name fits and is accessible', (tester) async {
        final library = _GapLibrary()
          ..readGate = Completer<void>()
          ..answer = _ok([_gap('Alien', 3, 5)]);
        final home = await _radarr(tester, library, size: const Size(320, 640));
        await _pumpRadarr(tester, home, textScale: scale, trueBlack: black);

        expect(tester.takeException(), isNull);
        expect(find.bySemanticsLabel('Loading $_heading'), findsOneWidget);
        expectTextFits(find.text(_heading));
        await expectAccessibleThroughout(
          tester,
          scrollable: _scroll(),
          bothThemes: !black,
        );
        await home.stop(tester);
      });
    }
  }

  testWidgets('coming back from the Seerr page of a movie reads the '
      'collections again', (tester) async {
    final (home, library) = await _seerr(
      tester,
      gaps: [_gap('Alien', 3, 5, title: 'Alien 4', tmdb: 10)],
    );
    expect(library.reads, 1);

    library.answer = _ok([_gap('Bond', 2, 3, title: 'Dr. No', tmdb: 30)]);
    await tester.tap(_card('Alien 4'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('item title-11'), findsOneWidget);
    expect(library.reads, 1);

    home.router.pop();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(library.reads, 2);
    expect(find.text('Dr. No'), findsWidgets);
    expect(find.text('Alien 4', skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('coming back from the add form reads the collections again', (
    tester,
  ) async {
    final library = _GapLibrary()
      ..answer = _ok([_gap('Alien', 3, 5, title: 'Alien 4', tmdb: 10)]);
    final home = await _radarr(tester, library);
    await _pumpRadarr(tester, home);
    expect(library.reads, 1);

    library.answer = _ok([_gap('Bond', 2, 3, title: 'Dr. No', tmdb: 30)]);
    await tester.tap(_card('Alien 4'));
    await tester.pumpAndSettle();
    expect(find.byType(AddScreen), findsOneWidget);
    expect(library.reads, 1);

    home.router.pop();
    await tester.pumpAndSettle();

    expect(library.reads, 2);
    expect(_titles(tester), ['Dr. No']);
    await home.stop(tester);
  });

  testWidgets('a read that is overtaken by a later one never replaces it', (
    tester,
  ) async {
    final slow = Completer<void>();
    final library = _GapLibrary()
      ..queuedGates.add(slow)
      ..answer = _ok([_gap('Alien', 3, 5, title: 'Alien 4', tmdb: 10)]);
    final home = await _radarr(tester, library);
    await _pumpRadarr(tester, home);
    expect(library.reads, 1);
    expect(_titles(tester), isEmpty);

    library.answer = _ok([_gap('Bond', 2, 3, title: 'Dr. No', tmdb: 30)]);
    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await tester.pump();
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(library.reads, 2);
    expect(_titles(tester), ['Dr. No']);

    slow.complete();
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(_titles(tester), ['Dr. No']);
    await home.stop(tester);
  });

  testWidgets('a collection read that throws anything says it could not be '
      'read and offers Retry', (tester) async {
    final library = _GapLibrary()..throws = ArgumentError('boom');
    final home = await _radarr(tester, library);
    await _pumpRadarr(tester, home);

    expect(tester.takeException(), isNull);
    expect(find.text('Could not read $_heading'), findsOneWidget);
    library
      ..throws = null
      ..answer = _ok([_gap('Alien', 3, 5, title: 'Alien 4')]);
    await tester.tap(find.bySemanticsLabel('Retry $_heading'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 200));
    expect(_titles(tester), ['Alien 4']);
    await home.stop(tester);
  });

  testWidgets('on the Radarr tab the collection rail sits above the import '
      'list rail', (tester) async {
    final library = _GapLibrary()
      ..answer = _ok([_gap('Alien', 3, 5, title: 'Alien 4')]);
    final lookup = _Radarr()
      ..movies = [
        AddCandidate(
          kind: MediaKind.movie,
          title: 'Listed Film',
          externalIds: const ExternalIds(tmdbId: 900),
          year: 2026,
        ),
      ];
    final home = await _radarr(tester, library, lookup: lookup);
    await _pumpRadarr(tester, home);

    expect(find.text('From your import lists'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(_heading)).dy,
      lessThan(tester.getTopLeft(find.text('From your import lists')).dy),
    );
    await home.stop(tester);
  });

  testWidgets('the rail follows Because you have, and Popular follows it', (
    tester,
  ) async {
    final (home, _) = await _seerr(
      tester,
      because: true,
      gaps: [_gap('Alien', 3, 5, title: 'Alien 4')],
    );

    final because = tester.getTopLeft(
      find.text('Because you have these movies'),
    );
    final finish = tester.getTopLeft(find.text(_heading));
    expect(because.dy, lessThan(finish.dy));
    expect(
      finish.dy,
      lessThan(tester.getTopLeft(find.text('Popular movies')).dy),
    );
    await home.stop(tester);
  });

  testWidgets('the Discover tab shows the rail after Because you have and '
      'before Popular', (tester) async {
    final (home, library) = await _seerr(
      tester,
      gaps: [_gap('Alien', 3, 5, title: 'Alien 4')],
    );

    expect(find.text(_heading), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(_heading)).dy,
      greaterThan(tester.getTopLeft(find.text('Trending')).dy),
    );
    expect(
      tester.getTopLeft(find.text(_heading)).dy,
      lessThan(tester.getTopLeft(find.text('Popular movies')).dy),
    );
    expect(library.reads, 1);
    await home.stop(tester);
  });

  testWidgets('on the Discover tab a poster opens the Seerr page of the '
      'movie', (tester) async {
    final (home, _) = await _seerr(
      tester,
      gaps: [_gap('Alien', 3, 5, title: 'Alien 4', tmdb: 10)],
    );

    await tester.tap(_card('Alien 4'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('item title-11'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('on the Discover tab nothing partly held leaves no rail', (
    tester,
  ) async {
    final (home, library) = await _seerr(tester);

    expect(library.reads, 1);
    expect(find.text(_heading), findsNothing);
    expect(find.text('Trending'), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('on the Discover tab a failed read is quiet and retries '
      'alone', (tester) async {
    final (home, library) = await _seerr(
      tester,
      prepare: (library) => library.answer = const Err(Unreachable()),
    );

    expect(find.text('Could not read $_heading'), findsOneWidget);
    expect(find.text('Trending Film'), findsWidgets);
    library.answer = _ok([_gap('Alien', 3, 5, title: 'Alien 4')]);
    await tester.tap(find.bySemanticsLabel('Retry $_heading'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Alien 4'), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('on the Discover tab a pull to refresh reads the collections '
      'again', (tester) async {
    final (home, library) = await _seerr(
      tester,
      gaps: [_gap('Alien', 3, 5, title: 'Alien 4')],
    );
    library.answer = _ok([_gap('Bond', 2, 3, title: 'Dr. No')]);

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

    expect(library.reads, 2);
    expect(find.text('Dr. No'), findsWidgets);
    expect(find.text('Alien 4', skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('on the Discover tab with artwork off no picture is requested', (
    tester,
  ) async {
    final counter = _countHttp();
    final spy = ArtworkSpy();
    final (home, _) = await _seerr(
      tester,
      gaps: [_gap('Alien', 3, 5, title: 'Alien 4', poster: true)],
      artwork: false,
      spy: spy,
    );

    expect(spy.served, isEmpty);
    expect(_realPictures(tester), 0);
    expect(counter.clients, 0);
    expect(
      find.descendant(
        of: _card('Alien 4'),
        matching: find.byType(ArtworkPlaceholder),
      ),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('the Discover tab fits 320 dp from 100% to 300% text and is '
        'accessible, $name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final (home, _) = await _seerr(
        tester,
        size: const Size(320, 2400),
        trueBlack: black,
        gaps: [
          _gap(
            'The Lord of the Rings and the Hobbit Cinematic Universe',
            3,
            12,
            title: 'A Very Long Film Title That Must Wrap Over Lines',
            status: MovieStatus.announced,
          ),
        ],
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(find.text(_heading));
        expectTextFits(find.textContaining('A Very Long Film Title'));
      }
      await expectAccessibleThroughout(
        tester,
        scrollable: find
            .descendant(
              of: find.byType(DiscoverBrowse),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await home.stop(tester);
    });
  }
}
