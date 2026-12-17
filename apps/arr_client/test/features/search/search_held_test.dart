library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/search/search_held.dart';
import 'package:arr_client/features/search/search_hit.dart';
import 'package:arr_client/features/search/search_tile.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import 'search_screen_test.dart';

class _SavedLibrary extends FakeLibrary {
  _SavedLibrary({
    super.itemKind,
    this.age = Duration.zero,
    this.broken = false,
  });

  final Duration age;

  final bool broken;

  var reads = 0;

  @override
  ServiceResult<Cached<LibraryItem>?> cachedItem(ItemRef ref) async {
    reads++;
    if (broken) throw StateError('the saved library is broken');
    return Ok(
      [
        for (final item in items)
          if (item.ref == ref)
            Cached(item, fetchedAt: DateTime.now().subtract(age)),
      ].firstOrNull,
    );
  }
}

Movie _movie(String instanceId, int id, ItemState state) => Movie(
  ref: ItemRef(instanceId: instanceId, kind: MediaKind.movie, remoteId: id),
  title: 'Film $id',
  sortTitle: 'film $id',
  monitored: state != ItemState.unmonitored,
  state: state,
);

Series _series(String instanceId, int id, int files, int episodes) => Series(
  ref: ItemRef(instanceId: instanceId, kind: MediaKind.series, remoteId: id),
  title: 'Show $id',
  sortTitle: 'show $id',
  monitored: true,
  state: ItemState.partial,
  episodeFileCount: files,
  episodeCount: episodes,
);

AddCandidate _held(
  Search search,
  String title,
  int id, {
  List<String> instances = const ['Films'],
}) => AddCandidate(
  kind: MediaKind.movie,
  title: title,
  year: 1979,
  externalIds: ExternalIds(tmdbId: id),
  existingRefs: [
    for (final name in instances)
      ItemRef(
        instanceId: search.ids[name]!,
        kind: MediaKind.movie,
        remoteId: id,
      ),
  ],
  sourceByInstance: {
    for (final name in instances) search.ids[name]!: {'tmdbId': id},
  },
);

const _words = {
  ItemState.downloaded: 'Downloaded',
  ItemState.missing: 'Missing',
  ItemState.downloading: 'Downloading',
  ItemState.unmonitored: 'Unmonitored',
  ItemState.unreleased: 'Unreleased',
  ItemState.needsAttention: 'Needs attention',
  ItemState.partial: 'Partly downloaded',
};

class _NoScope extends ScopeNotifier {
  @override
  ProfileScope? build() => null;
}

SearchHit _hit() => SearchHit.fromLookup(
  'a',
  AddCandidate(
    kind: MediaKind.movie,
    title: 'A title long enough to need more than one line of a small phone',
    externalIds: const ExternalIds(tmdbId: 1),
    overview: 'The crew of a ship answers a signal.',
    existingRefs: const [],
    sourceByInstance: const {},
  ),
);

Widget _tile(List<HeldLine> lines) => ProviderScope(
  overrides: [scopeProvider.overrideWith(_NoScope.new)],
  child: MaterialApp(
    theme: ArrTheme.light(),
    darkTheme: ArrTheme.dark(),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: SingleChildScrollView(
        child: SearchTile(
          hit: _hit(),
          libraries: lines,
          margin: 16,
          onTap: () {},
        ),
      ),
    ),
  ),
);

void main() {
  for (final MapEntry(key: state, value: word) in _words.entries) {
    testWidgets('a held title says $word with its icon', (tester) async {
      final library = _SavedLibrary();
      final search = await Search.start(
        tester,
        movieLibraries: {'Films': library},
      );
      library.items = [_movie(search.ids['Films']!, 7, state)];
      await typeAndWait(tester, 'film');
      search['Films'].answer([_held(search, 'Film 7', 7)]);
      search['Films 4K'].answer([]);
      search['Shows'].answer([]);
      await tester.pumpAndSettle();

      expect(find.text(word), findsOneWidget);
      expect(find.text('In Films'), findsOneWidget);
      expect(find.text('State not read'), findsNothing);
      final chip = find.ancestor(
        of: find.text(word),
        matching: find.byType(StateChip),
      );
      expect(chip, findsOneWidget);
      expect(
        find.descendant(of: chip, matching: find.byIcon(state.stateIcon)),
        findsOneWidget,
      );
      expect(library.reads, 1);
      expect(library.listed, 0);
      await search.stop(tester);
    });
  }

  testWidgets('two instances holding the same title each say their state', (
    tester,
  ) async {
    final plain = _SavedLibrary();
    final fourK = _SavedLibrary();
    final search = await Search.start(
      tester,
      movieLibraries: {'Films': plain, 'Films 4K': fourK},
    );
    plain.items = [_movie(search.ids['Films']!, 7, ItemState.downloaded)];
    fourK.items = [_movie(search.ids['Films 4K']!, 7, ItemState.missing)];
    await typeAndWait(tester, 'film');
    search['Films'].answer([
      _held(search, 'Film 7', 7, instances: ['Films']),
    ]);
    search['Films 4K'].answer([
      _held(search, 'Film 7', 7, instances: ['Films 4K']),
    ]);
    search['Shows'].answer([]);
    await tester.pumpAndSettle();

    expect(find.text('In Films'), findsOneWidget);
    expect(find.text('In Films 4K'), findsOneWidget);
    expect(find.text('Downloaded'), findsOneWidget);
    expect(find.text('Missing'), findsOneWidget);
    await search.stop(tester);
  });

  testWidgets('a saved library older than a day, absent or broken is '
      'not guessed', (tester) async {
    final old = _SavedLibrary(age: const Duration(days: 1, minutes: 1));
    final broken = _SavedLibrary(broken: true);
    final search = await Search.start(
      tester,
      movieLibraries: {'Films': old, 'Films 4K': broken},
    );
    old.items = [
      _movie(search.ids['Films']!, 1, ItemState.downloaded),
      _movie(search.ids['Films']!, 3, ItemState.downloaded),
    ];
    await typeAndWait(tester, 'film');
    search['Films'].answer([
      _held(search, 'Old 1', 1),
      _held(search, 'Absent 2', 2),
    ]);
    search['Films 4K'].answer([
      _held(search, 'Broken 3', 3, instances: ['Films 4K']),
    ]);
    search['Shows'].answer([]);
    await tester.pumpAndSettle();

    expect(find.text('State not read'), findsNWidgets(3));
    expect(find.text('Downloaded'), findsNothing);
    expect(find.text('In Films'), findsNWidgets(2));
    expect(find.text('In Films 4K'), findsOneWidget);
    await search.stop(tester);
  });

  testWidgets('a series says its episodes on disk of all', (tester) async {
    final shows = _SavedLibrary(itemKind: MediaKind.series);
    final search = await Search.start(tester, showLibraries: {'Shows': shows});
    shows.items = [_series(search.ids['Shows']!, 9, 34, 40)];
    await typeAndWait(tester, 'show');
    search['Films'].answer([]);
    search['Films 4K'].answer([]);
    search['Shows'].answer([
      AddCandidate(
        kind: MediaKind.series,
        title: 'Show 9',
        externalIds: const ExternalIds(tvdbId: 9),
        existingRefs: [
          ItemRef(
            instanceId: search.ids['Shows']!,
            kind: MediaKind.series,
            remoteId: 9,
          ),
        ],
        sourceByInstance: {
          search.ids['Shows']!: {'tvdbId': 9},
        },
      ),
    ]);
    await tester.pumpAndSettle();
    await tester.tap(tab('Series (1)'));
    await tester.pumpAndSettle();

    expect(find.text('34 of 40 episodes'), findsOneWidget);
    expect(find.text('Partly downloaded'), findsOneWidget);
    await search.stop(tester);
  });

  testWidgets('200 held results build lazily and read only what is shown', (
    tester,
  ) async {
    final library = _SavedLibrary();
    final search = await Search.start(
      tester,
      movieLibraries: {'Films': library},
    );
    library.items = [
      for (var i = 0; i < 200; i++)
        _movie(search.ids['Films']!, i, ItemState.missing),
    ];
    await typeAndWait(tester, 'film');
    search['Films'].answer([
      for (var i = 0; i < 200; i++) _held(search, 'Film $i', i),
    ]);
    search['Films 4K'].answer([]);
    search['Shows'].answer([]);
    await tester.pumpAndSettle();

    final built = find.byType(SearchTile, skipOffstage: false).evaluate().length;
    expect(built, greaterThan(0));
    expect(built, lessThan(30));
    expect(library.reads, built);
    expect(library.listed, 0);
    await search.stop(tester);
  });

  testWidgets('the spoken label reads title, service and state', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final library = _SavedLibrary();
    final search = await Search.start(
      tester,
      movieLibraries: {'Films': library},
    );
    library.items = [_movie(search.ids['Films']!, 7, ItemState.missing)];
    await typeAndWait(tester, 'film');
    search['Films'].answer([_held(search, 'Film 7', 7)]);
    search['Films 4K'].answer([]);
    search['Shows'].answer([]);
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel(RegExp('Film 7.*In Films.*Missing', dotAll: true)),
      findsOneWidget,
    );
    semantics.dispose();
    await search.stop(tester);
  });

  group('the tile', () {
    for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets('fits 320 dp at text $scale in every state', (tester) async {
        useScreenSize(tester, 320);
        useTextScale(tester, scale);
        await tester.pumpWidget(
          _tile([
            for (final state in ItemState.values)
              HeldLine(
                name: 'A service with a long name',
                held: HeldRead(state: state, files: 1234, episodes: 5678),
              ),
            const HeldLine(name: 'Films 4K', held: HeldUnread()),
            const HeldLine(name: 'Loading', held: HeldLoading()),
          ]),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expectTextFits(find.byType(Text));
        expect(find.text('State not read'), findsOneWidget);
      });
    }

    testWidgets('is accessible in light, dark and true black', (tester) async {
      useScreenSize(tester, 320);
      useTextScale(tester, 3);
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _tile([
          for (final state in ItemState.values)
            HeldLine(
              name: 'Films',
              held: HeldRead(state: state, files: 3, episodes: 4),
            ),
          const HeldLine(name: 'Films 4K', held: HeldUnread()),
        ]),
      );
      await tester.pumpAndSettle();
      await expectAccessible(tester);
      semantics.dispose();
    });

    testWidgets('says a loading state nothing', (tester) async {
      await tester.pumpWidget(
        _tile(const [HeldLine(name: 'Films', held: HeldLoading())]),
      );
      await tester.pumpAndSettle();

      expect(find.text('In Films'), findsOneWidget);
      expect(find.byType(StateChip), findsNothing);
      expect(find.text('State not read'), findsNothing);
    });
  });
}
