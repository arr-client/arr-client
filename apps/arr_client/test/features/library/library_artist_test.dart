library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/library/library_details.dart';
import 'package:arr_client/features/library/library_display_data.dart';
import 'package:arr_client/features/library/library_display_sheet.dart';
import 'package:arr_client/features/library/state_appearance.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/navigation_test.dart' show usePhone;
import '../../app/support.dart';
import 'library_screen_test.dart'
    show closeSheet, openFilters, openLibrary, pumpSome, shown;
import 'ordering_support.dart';

const _titles = ['Alpha', 'Beta', 'Delta', 'Gamma'];

const _options = [
  ServerOption(kind: ServerOptionKind.qualityProfile, id: 4, label: 'Lossless'),
  ServerOption(
    kind: ServerOptionKind.metadataProfile,
    id: 1,
    label: 'Standard',
  ),
  ServerOption(kind: ServerOptionKind.metadataProfile, id: 2, label: 'Deep'),
];

final _music = <String, ScriptedOrdering>{};

class _Music extends FakeModule {
  _Music()
    : super(
        'music',
        offers: {CapabilityKind.library},
        itemKind: MediaKind.artist,
        category: ModuleCategory.music,
        library: (context) => _music[context.instance.name]!,
      );
}

Artist _artist(
  String title,
  String instance,
  int id, {
  int files = 34,
  int tracks = 40,
  int albums = 3,
  ItemState state = ItemState.partial,
  SeriesStatus status = SeriesStatus.continuing,
  bool monitored = true,
  String? type = 'Group',
  List<String> genres = const [],
  int metadataProfile = 1,
}) => Artist(
  ref: ItemRef(instanceId: instance, kind: MediaKind.artist, remoteId: id),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: monitored,
  state: state,
  status: status,
  artistType: type,
  genres: genres,
  albumCount: albums,
  trackFileCount: files,
  trackCount: tracks,
  totalTrackCount: tracks,
  qualityProfileId: 4,
  metadataProfileId: metadataProfile,
);

List<Artist> _artists(String id) => [
  _artist('Alpha', id, 1, genres: ['Rock']),
  _artist(
    'Beta',
    id,
    2,
    files: 12,
    tracks: 12,
    albums: 1,
    state: ItemState.downloaded,
    status: SeriesStatus.ended,
    type: 'Person',
    genres: ['Pop', 'Rock'],
    metadataProfile: 2,
  ),
  _artist(
    'Delta',
    id,
    3,
    files: 0,
    tracks: 9,
    albums: 2,
    state: ItemState.missing,
    type: 'Person',
  ),
  _artist(
    'Gamma',
    id,
    4,
    files: 0,
    tracks: 0,
    albums: 5,
    state: ItemState.unmonitored,
    status: SeriesStatus.unknown,
    monitored: false,
    type: null,
  ),
];

Map<String, Map<String, LibraryFact>> _facts() => {
  'trackProgress': {
    'Alpha': const ProgressFact(files: 34, episodes: 40),
    'Beta': const ProgressFact(files: 12, episodes: 12),
    'Delta': const ProgressFact(files: 0, episodes: 9),
    'Gamma': const ProgressFact(files: 0, episodes: 0),
  },
  'albums': {
    'Alpha': const CountFact(3),
    'Beta': const CountFact(1),
    'Delta': const CountFact(2),
    'Gamma': const CountFact(5),
  },
  'tracks': {
    'Alpha': const CountFact(40),
    'Beta': const CountFact(12),
    'Delta': const CountFact(9),
  },
  'lastAlbum': {'Alpha': DateFact(DateTime.utc(2008, 4, 8, 12))},
  'nextAlbum': {'Beta': DateFact(DateTime.utc(2031, 5, 20, 12))},
  'metadataProfile': {
    'Alpha': const TextFact('Standard'),
    'Beta': const TextFact('Deep'),
  },
};

Future<(TestApp, String)> _start(
  WidgetTester tester,
  Size size, {
  List<Artist> Function(String id)? items,
}) async {
  usePhone(tester, size);
  _music.clear();
  final module = _Music();
  final app = await TestApp.start(tester, modules: [module]);
  final library = ScriptedOrdering(
    itemKind: MediaKind.artist,
    serverOptions: _options,
    sorts: lidarrFields,
    facetNames: lidarrFacets,
    facts: _facts(),
    quick: {
      'missing': {'Alpha', 'Delta'},
      'continuing': {'Alpha', 'Delta'},
      'ended': {'Beta'},
    },
    facets: {
      facetArtistType: {
        'Alpha': {'Group'},
        'Beta': {'Person'},
        'Delta': {'Person'},
      },
      facetGenre: {
        'Alpha': {'Rock'},
        'Beta': {'Pop', 'Rock'},
      },
      facetMetadataProfile: {
        'Alpha': {'1'},
        'Beta': {'2'},
        'Delta': {'1'},
      },
    },
  );
  _music['Music'] = library;
  final id = await app.add(module, 'Music');
  library.items = (items ?? _artists)(id);
  return (app, id);
}

Future<void> _chooseSort(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Sort'));
  await tester.pumpAndSettle();
  final item = find.widgetWithText(CheckedPopupMenuItem<LibrarySort>, label);
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}

Finder _chip(String label) => find.widgetWithText(ChoiceChip, label);

Future<void> _choose(WidgetTester tester, String label) async {
  await tester.ensureVisible(_chip(label));
  await tester.pumpAndSettle();
  await tester.tap(_chip(label));
  await tester.pumpAndSettle();
}

Finder _option(String text) => find.widgetWithText(FilterChip, text);

class _Displays extends LibraryDisplayNotifier {
  _Displays(super.kind);

  @override
  LibraryDisplays build() => const LibraryDisplays();
}

void main() {
  group('the progress of an artist', () {
    test('counts the tracks with a file over the tracks wanted', () {
      final progress = progressOf(_artist('A', 'x', 1))!;
      expect(progress.files, 34);
      expect(progress.episodes, 40);
      expect(progress.percent, 85);
      expect(progress.tracks, isTrue);
      expect(progress.downloading, 0);
    });

    test('takes the state of the artist, partly downloaded in orange', () {
      expect(progressOf(_artist('A', 'x', 1))!.state, ItemState.partial);
      expect(
        progressOf(_artist('A', 'x', 1, state: ItemState.missing))!.state,
        ItemState.missing,
      );
      expect(
        progressOf(_artist('A', 'x', 1, state: ItemState.downloading))!.state,
        ItemState.downloading,
      );
      expect(
        progressOf(_artist('A', 'x', 1, state: ItemState.downloaded))!.state,
        ItemState.downloaded,
      );
    });
  });

  group('the display options of an artist', () {
    test('the overview names the albums and has no network or seasons', () {
      final offered = LibraryDisplay.offered(
        LibraryLayout.overview,
        kind: MediaKind.artist,
      );
      expect(offered, contains(LibraryDetail.albums));
      expect(offered, isNot(contains(LibraryDetail.network)));
      expect(offered, isNot(contains(LibraryDetail.seasons)));
      expect(offered, contains(LibraryDetail.progress));
    });

    test('the grid and the list keep the progress and the search', () {
      for (final layout in [LibraryLayout.grid, LibraryLayout.list]) {
        final offered = LibraryDisplay.offered(layout, kind: MediaKind.artist);
        expect(offered, contains(LibraryDetail.progress));
        expect(offered, contains(LibraryDetail.searchAction));
        expect(offered, isNot(contains(LibraryDetail.albums)));
      }
    });

    test('the albums are shown in the overview from the start', () {
      expect(
        LibraryDisplay.defaultsFor(
          LibraryLayout.overview,
          kind: MediaKind.artist,
        ).shows(LibraryDetail.albums),
        isTrue,
      );
    });

    testWidgets('the sheet offers the album count and the progress bar', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            libraryDisplayProvider(MediaKind.artist)
                .overrideWith(() => _Displays(MediaKind.artist)),
          ],
          child: MaterialApp(
            theme: ArrTheme.light(),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: LibraryDisplaySheet(
                kind: MediaKind.artist,
                layout: LibraryLayout.overview,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Show album count'), findsOneWidget);
      expect(find.text('Show detailed progress bar'), findsOneWidget);
      expect(find.text('Show season count'), findsNothing);
    });
  });

  group('the library screen of artists', () {
    testWidgets('the sort menu offers every key of the artist index', (
      tester,
    ) async {
      final (app, _) = await _start(tester, const Size(400, 800));
      await openLibrary(tester, app);

      await tester.tap(find.byTooltip('Sort'));
      await tester.pumpAndSettle();
      final labels = [
        'Title',
        'Monitored status',
        'Quality profile',
        'Metadata profile',
        'Last album',
        'Next album',
        'Date added',
        'Albums',
        'Tracks',
        'Track progress',
        'Size on disk',
        'Path',
        'Tags',
      ];
      final offered = <String>[];
      for (final label in labels) {
        final item = find.widgetWithText(
          CheckedPopupMenuItem<LibrarySort>,
          label,
        );
        await tester.ensureVisible(item);
        await tester.pumpAndSettle();
        if (item.evaluate().isNotEmpty) offered.add(label);
      }
      expect(offered, labels);
      expect(
        find.widgetWithText(CheckedPopupMenuItem<LibrarySort>, 'Year'),
        findsNothing,
      );
      await app.stop(tester);
    });

    testWidgets('a stored year sort shows the title as the one in use', (
      tester,
    ) async {
      final (app, _) = await _start(tester, const Size(400, 800));
      await app.services.preferences.saveView(
        await app.activeProfile,
        MediaKind.artist,
        const LibraryView(sort: LibrarySort(field: 'year')),
      );
      await openLibrary(tester, app);
      await pumpSome(tester);

      await tester.tap(find.byTooltip('Sort'));
      await tester.pumpAndSettle();
      final ticked = [
        for (final item in tester.widgetList<CheckedPopupMenuItem<LibrarySort>>(
          find.byType(CheckedPopupMenuItem<LibrarySort>),
        ))
          if (item.checked && item.value!.field != 'year') item.value!.field,
      ];

      expect(ticked, contains('title'));
      await app.stop(tester);
    });

    testWidgets('the chips narrow the artists by status and missing tracks', (
      tester,
    ) async {
      final (app, _) = await _start(tester, const Size(400, 800));
      await openLibrary(tester, app);
      for (final label in [
        'All',
        'Monitored',
        'Unmonitored',
        'Missing',
        'Continuing',
        'Ended',
      ]) {
        expect(_chip(label), findsOneWidget, reason: label);
      }

      await _choose(tester, 'Missing');
      expect(shown(tester, _titles), ['Alpha', 'Delta']);
      await _choose(tester, 'Ended');
      expect(shown(tester, _titles), ['Beta']);
      await _choose(tester, 'Continuing');
      expect(shown(tester, _titles), ['Alpha', 'Delta']);
      await _choose(tester, 'Unmonitored');
      expect(shown(tester, _titles), ['Gamma']);
      await _choose(tester, 'Monitored');
      expect(shown(tester, _titles), ['Alpha', 'Beta', 'Delta']);
      await app.stop(tester);
    });

    testWidgets('the filter sheet offers the type, the genre and the profile', (
      tester,
    ) async {
      final (app, _) = await _start(tester, const Size(400, 800));
      await openLibrary(tester, app);
      await openFilters(tester);

      for (final heading in ['Artist type', 'Genre', 'Metadata profile']) {
        expect(find.text(heading), findsOneWidget, reason: heading);
      }
      expect(find.text('Network'), findsNothing);
      expect(find.text('Series type'), findsNothing);
      for (final label in [
        'Group, 1',
        'Person, 2',
        'Rock, 2',
        'Pop, 1',
        'Standard, 2',
        'Deep, 1',
      ]) {
        await tester.ensureVisible(_option(label));
        expect(_option(label), findsOneWidget, reason: label);
      }

      await tester.tap(_option('Person, 2'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(_option('Deep, 1'));
      await tester.tap(_option('Deep, 1'));
      await tester.pumpAndSettle();
      await closeSheet(tester);
      expect(shown(tester, _titles), ['Beta']);
      expect(find.textContaining('Metadata profile: Deep'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('a tile shows the fact of the order', (tester) async {
      final (app, _) = await _start(tester, const Size(400, 900));
      await openLibrary(tester, app);

      await _chooseSort(tester, 'Albums');
      expect(find.text('3 albums'), findsOneWidget);
      expect(find.text('1 album'), findsOneWidget);
      await _chooseSort(tester, 'Tracks');
      expect(find.text('40 tracks'), findsOneWidget);
      await _chooseSort(tester, 'Track progress');
      expect(find.text('85% (34/40)'), findsWidgets);
      await _chooseSort(tester, 'Last album');
      expect(find.textContaining('2008'), findsOneWidget);
      expect(find.text('No album released'), findsNWidgets(3));
      await _chooseSort(tester, 'Next album');
      expect(find.textContaining('2031'), findsOneWidget);
      expect(find.text('No next album'), findsNWidgets(3));
      await _chooseSort(tester, 'Metadata profile');
      expect(find.text('Standard'), findsWidgets);
      await app.stop(tester);
    });

    testWidgets('sorting by track progress puts the fullest first', (
      tester,
    ) async {
      final (app, _) = await _start(tester, const Size(400, 900));
      await openLibrary(tester, app);

      await _chooseSort(tester, 'Track progress');

      expect(shown(tester, _titles), ['Beta', 'Gamma', 'Alpha', 'Delta']);
      await app.stop(tester);
    });

    for (final layout in LibraryLayout.values) {
      for (final (width, scale, trueBlack) in [
        (320.0, 2.0, false),
        (412.0, 1.0, false),
        (320.0, 2.0, true),
      ]) {
        testWidgets('names the status, the albums and the tracks in the '
            '${layout.name} at $scale x on $width dp'
            '${trueBlack ? ' in true black' : ''}', (tester) async {
          final (app, _) = await _start(
            tester,
            Size(width, 900),
            items: (id) => _artists(id).take(2).toList(),
          );
          useTextScale(tester, scale);
          await app.services.preferences.setTrueBlack(trueBlack);
          if (layout != LibraryLayout.grid) {
            await app.services.preferences.saveView(
              await app.activeProfile,
              MediaKind.artist,
              LibraryView(layout: layout),
            );
          }
          if (layout == LibraryLayout.list) {
            await app.services.preferences.saveLibraryDisplays(
              await app.activeProfile,
              MediaKind.artist,
              const LibraryDisplays().replacing(
                LibraryLayout.list,
                const LibraryDisplay(shown: {LibraryDetail.progress}),
              ),
            );
          }
          final semantics = tester.ensureSemantics();
          await openLibrary(tester, app);
          await pumpSome(tester);

          expect(find.text('Continuing'), findsNWidgets(2));
          expect(find.text('Ended'), findsNWidgets(2));
          expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);
          expect(find.byIcon(Icons.stop_circle_outlined), findsNWidgets(2));
          expect(
            find.bySemanticsLabel(
              RegExp(
                r'Alpha.*Artist status: Continuing.*85% \(34 of 40 tracks\)',
              ),
            ),
            findsOneWidget,
          );
          expect(
            find.bySemanticsLabel(RegExp(r'Beta.*Artist status: Ended')),
            findsOneWidget,
          );
          if (layout == LibraryLayout.grid) {
            expect(find.text('34/40'), findsOneWidget);
            expect(find.byIcon(ItemState.partial.icon), findsWidgets);
          } else if (layout == LibraryLayout.list) {
            expect(find.text('85% (34/40)'), findsOneWidget);
          } else {
            expect(find.text('3 albums'), findsOneWidget);
            expect(find.text('85% (34/40)'), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
          await expectAccessibleThroughout(tester);
          semantics.dispose();
          await app.stop(tester);
        });
      }
    }

    testWidgets('an artist without a status names none', (tester) async {
      final (app, _) = await _start(tester, const Size(412, 900));
      final semantics = tester.ensureSemantics();
      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(
        find.bySemanticsLabel(RegExp(r'Gamma(?!.*Artist status)')),
        findsOneWidget,
      );
      semantics.dispose();
      await app.stop(tester);
    });
  });
}
