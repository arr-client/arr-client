library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/library/library_entry.dart';
import 'package:arr_client/features/library/library_overview_tile.dart';
import 'package:arr_client/features/library/library_tiles.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/navigation_test.dart' show open, usePhone;
import '../../app/support.dart';
import 'library_screen_test.dart' show openLibrary, pumpSome;
import 'manage_test.dart' show FakeCommands;

const _plot =
    'A long plot that goes on and on about the people of a small town, '
    'their secrets, and the winter that changed all of them for good, '
    'told over many seasons with a very large cast of characters.';

const _options = [
  ServerOption(kind: ServerOptionKind.qualityProfile, id: 2, label: 'HD-1080p'),
  ServerOption(kind: ServerOptionKind.tag, id: 5, label: 'kids'),
  ServerOption(kind: ServerOptionKind.tag, id: 6, label: 'anime'),
];

final _shows = <String, FakeLibrary>{};
final _commands = <String, FakeCommands>{};

class _ShowsModule extends FakeModule {
  _ShowsModule()
    : super(
        'shows',
        offers: {CapabilityKind.library, CapabilityKind.command},
        itemKind: MediaKind.series,
        category: ModuleCategory.series,
        library: (context) => _shows[context.instance.name]!,
      );

  @override
  T? capability<T extends Capability>(InstanceContext context) =>
      T == CommandProvider
      ? _commands[context.instance.name] as T?
      : super.capability<T>(context);
}

final _module = _ShowsModule();

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

Series _series(
  String title, {
  String instance = 'x',
  int id = 1,
  String? overview = _plot,
  ItemState state = ItemState.downloaded,
  bool monitored = true,
}) => Series(
  ref: ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: monitored,
  state: state,
  year: 2019,
  overview: overview,
  network: 'HBO',
  qualityProfileId: 2,
  tagIds: const {5, 6},
  path: '/tv/$title',
  sizeOnDisk: 3 * 1024 * 1024 * 1024,
  addedAt: DateTime.utc(2026, 1, 5),
  previousAiring: DateTime.utc(2026, 11, 20),
  seasonCount: 3,
  episodeFileCount: 5,
  episodeCount: 10,
  totalEpisodeCount: 12,
);

Future<TestApp> _start(WidgetTester tester, [Size? size]) async {
  usePhone(tester, size ?? const Size(400, 800));
  _shows.clear();
  _commands.clear();
  return TestApp.start(tester, modules: [_module]);
}

Future<String> _add(TestApp app, List<Series> Function(String id) items) async {
  final library = FakeLibrary(
    itemKind: MediaKind.series,
    serverOptions: _options,
  );
  _shows['Shows'] = library;
  _commands['Shows'] = FakeCommands();
  final id = await app.add(_module, 'Shows');
  library.items = items(id);
  return id;
}

Future<void> _chooseLayout(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Layout'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(CheckedPopupMenuItem<Object>, label));
  await pumpSome(tester);
}

Future<void> _openOptions(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Layout'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Display options'));
  await tester.pumpAndSettle();
}

Future<void> _toggle(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Future<void> _done(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Done'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Done'));
  await pumpSome(tester);
}

Widget _app(Widget body, {ThemeData? theme}) => MaterialApp(
  theme: theme ?? ArrTheme.light(),
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: body),
);

const _everything = LibraryDisplay(
  posterSize: PosterSize.large,
  shown: {
    LibraryDetail.title,
    LibraryDetail.monitored,
    LibraryDetail.network,
    LibraryDetail.qualityProfile,
    LibraryDetail.previousAiring,
    LibraryDetail.added,
    LibraryDetail.seasons,
    LibraryDetail.path,
    LibraryDetail.size,
    LibraryDetail.tags,
    LibraryDetail.searchAction,
    LibraryDetail.progress,
  },
);

const _names = LibraryNames(
  profiles: {2: 'HD-1080p'},
  tags: {5: 'kids', 6: 'anime'},
);

Widget _overviewTile({
  required LibraryDisplay display,
  Series? series,
  String? plot = _plot,
  VoidCallback? onSearch,
}) => LibraryOverviewTile(
  entry: LibraryEntry(series ?? _series('Alpha', overview: plot)),
  artwork: _NoArtwork(),
  display: display,
  names: _names,
  onTap: () {},
  onSearch: onSearch ?? () {},
);

void main() {
  group('the overview view of the library of series', () {
    setUp(() {
      _shows.clear();
      _commands.clear();
    });

    testWidgets('is offered next to the grid and the list', (tester) async {
      final app = await _start(tester);
      await _add(app, (id) => [_series('Alpha', instance: id)]);
      await openLibrary(tester, app);
      await pumpSome(tester);

      await tester.tap(find.byTooltip('Layout'));
      await tester.pumpAndSettle();

      for (final label in ['Grid', 'List', 'Overview']) {
        expect(
          find.widgetWithText(CheckedPopupMenuItem<Object>, label),
          findsOneWidget,
        );
      }
      await app.stop(tester);
    });

    testWidgets('shows the poster beside the plot and the facts', (
      tester,
    ) async {
      final app = await _start(tester);
      await _add(app, (id) => [_series('Alpha', instance: id)]);
      await openLibrary(tester, app);
      await pumpSome(tester);
      expect(find.text(_plot), findsNothing);

      await _chooseLayout(tester, 'Overview');

      expect(find.byType(LibraryOverviewTile), findsOneWidget);
      expect(find.text(_plot), findsOneWidget);
      expect(tester.widget<Text>(find.text(_plot)).maxLines, 3);
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Caught up'), findsOneWidget);
      expect(find.text('HBO'), findsOneWidget);
      expect(find.text('HD-1080p'), findsOneWidget);
      expect(find.text('3 seasons'), findsOneWidget);
      expect(find.text('Monitored'), findsOneWidget);
      expect(find.text('50% (5/10)'), findsOneWidget);
      expect(find.text('/tv/Alpha'), findsNothing);
      expect(find.text('anime, kids'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('drops a row that has nothing to show', (tester) async {
      final app = await _start(tester);
      await _add(app, (id) => [_series('Alpha', instance: id, overview: null)]);
      await openLibrary(tester, app);
      await _chooseLayout(tester, 'Overview');

      expect(find.byType(LibraryOverviewTile), findsOneWidget);
      expect(find.text(_plot), findsNothing);
      await app.stop(tester);
    });

    testWidgets('reads as one sentence to a screen reader', (tester) async {
      final app = await _start(tester);
      await _add(app, (id) => [_series('Alpha', instance: id)]);
      final semantics = tester.ensureSemantics();
      await openLibrary(tester, app);
      await _chooseLayout(tester, 'Overview');

      expect(
        find.bySemanticsLabel(
          'Alpha, 2019, Caught up, Monitored, Network HBO, '
          'Quality profile HD-1080p, 3 seasons, 50% (5 of 10 episodes), '
          '$_plot',
        ),
        findsOneWidget,
      );
      semantics.dispose();
      await app.stop(tester);
    });

    testWidgets('keeps its options for the profile and for each view', (
      tester,
    ) async {
      final app = await _start(tester);
      await _add(app, (id) => [_series('Alpha', instance: id)]);
      await openLibrary(tester, app);
      await _chooseLayout(tester, 'Overview');

      await _openOptions(tester);
      expect(find.text('Display options, Overview view'), findsOneWidget);
      await _toggle(tester, 'Show path');
      await _toggle(tester, 'Show network');
      await _toggle(tester, 'Large');
      await _done(tester);

      expect(find.text('/tv/Alpha'), findsOneWidget);
      expect(find.text('HBO'), findsNothing);
      expect(
        tester.getSize(find.byType(ArtworkPoster).first).width,
        LibraryOverviewTile.posterWidth(PosterSize.large),
      );

      final profile = await app.activeProfile;
      final saved = await app.services.preferences.libraryDisplays(
        profile,
        MediaKind.series,
      );
      final overview = saved.of(LibraryLayout.overview);
      expect(overview.posterSize, PosterSize.large);
      expect(overview.shows(LibraryDetail.path), isTrue);
      expect(overview.shows(LibraryDetail.network), isFalse);
      expect(
        saved.of(LibraryLayout.grid),
        LibraryDisplay.defaultsFor(LibraryLayout.grid),
      );
      expect(
        await app.services.preferences.libraryDisplays(
          profile,
          MediaKind.movie,
        ),
        const LibraryDisplays(),
      );

      await _chooseLayout(tester, 'Grid');
      expect(find.byType(LibraryOverviewTile), findsNothing);
      expect(find.text('/tv/Alpha'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('is remembered when the view is chosen again', (tester) async {
      final app = await _start(tester);
      await _add(app, (id) => [_series('Alpha', instance: id)]);
      final profile = await app.activeProfile;
      await app.services.preferences.saveLibraryDisplays(
        profile,
        MediaKind.series,
        const LibraryDisplays().replacing(
          LibraryLayout.overview,
          const LibraryDisplay(shown: {LibraryDetail.tags}),
        ),
      );
      await app.services.preferences.saveView(
        profile,
        MediaKind.series,
        const LibraryView(layout: LibraryLayout.overview),
      );

      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(find.byType(LibraryOverviewTile), findsOneWidget);
      expect(find.text('anime, kids'), findsOneWidget);
      expect(find.text('HBO'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('puts the options of a view back to the defaults', (
      tester,
    ) async {
      final app = await _start(tester);
      await _add(app, (id) => [_series('Alpha', instance: id)]);
      await openLibrary(tester, app);
      await _chooseLayout(tester, 'Overview');
      await _openOptions(tester);
      await _toggle(tester, 'Show path');

      await _toggle(tester, 'Use the defaults');

      final saved = await app.services.preferences.libraryDisplays(
        await app.activeProfile,
        MediaKind.series,
      );
      expect(saved, const LibraryDisplays());
      await app.stop(tester);
    });

    testWidgets('searches a series after the same confirmation as a search '
        'of the selection', (tester) async {
      final app = await _start(tester);
      await _add(app, (id) => [_series('Alpha', instance: id)]);
      await openLibrary(tester, app);
      await _chooseLayout(tester, 'Overview');
      expect(find.byTooltip('Search for Alpha'), findsNothing);
      await _openOptions(tester);
      await _toggle(tester, 'Show search action');
      await _done(tester);

      await tester.tap(find.byTooltip('Search for Alpha'));
      await tester.pumpAndSettle();

      expect(find.text('Search 1 title?'), findsOneWidget);
      expect(_commands['Shows']!.searches, isEmpty);
      await tester.tap(find.text('Search 1 title'));
      await pumpSome(tester);
      expect(_commands['Shows']!.searches, hasLength(1));
      await tester.pump(const Duration(seconds: 3));
      await app.stop(tester);
    });

    testWidgets('does not search when the confirmation is declined', (
      tester,
    ) async {
      final app = await _start(tester);
      await _add(app, (id) => [_series('Alpha', instance: id)]);
      await openLibrary(tester, app);
      await _chooseLayout(tester, 'Overview');
      await _openOptions(tester);
      await _toggle(tester, 'Show search action');
      await _done(tester);

      await tester.tap(find.byTooltip('Search for Alpha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await pumpSome(tester);

      expect(_commands['Shows']!.searches, isEmpty);
      await app.stop(tester);
    });

    testWidgets('adds the same options to the grid and the list', (
      tester,
    ) async {
      final app = await _start(tester);
      await _add(app, (id) => [_series('Alpha', instance: id)]);
      await openLibrary(tester, app);
      await pumpSome(tester);

      await _openOptions(tester);
      expect(find.text('Display options, Grid view'), findsOneWidget);
      expect(find.text('Show title'), findsOneWidget);
      await _toggle(tester, 'Show quality profile');
      await _done(tester);
      expect(find.text('HD-1080p'), findsOneWidget);
      expect(find.text('5/10'), findsOneWidget);

      await _openOptions(tester);
      await _toggle(tester, 'Show detailed progress bar');
      await _done(tester);
      expect(find.text('5/10'), findsNothing);

      await _chooseLayout(tester, 'List');
      await _openOptions(tester);
      expect(find.text('Display options, List view'), findsOneWidget);
      expect(find.text('Show title'), findsNothing);
      expect(find.text('Poster size'), findsNothing);
      await _toggle(tester, 'Show quality profile');
      await _done(tester);
      expect(find.textContaining('HD-1080p'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('lets the grid grow its posters with the size chosen', (
      tester,
    ) async {
      final app = await _start(tester);
      await _add(app, (id) => [_series('Alpha', instance: id)]);
      await openLibrary(tester, app);
      await pumpSome(tester);
      final medium = tester.getSize(find.byType(ArtworkPoster).first).width;

      await _openOptions(tester);
      await tester.tap(find.text('Large'));
      await tester.pumpAndSettle();
      await _done(tester);
      final large = tester.getSize(find.byType(ArtworkPoster).first).width;

      expect(large, greaterThan(medium));
      await app.stop(tester);
    });
  });

  group('the library screen of series', () {
    for (final layout in LibraryLayout.values) {
      for (final (width, scale) in [
        (narrowWidth, largestTextScale),
        (412.0, 1.0),
      ]) {
        testWidgets(
          'is accessible as ${layout.name} with every option on at $scale x '
          'text on $width dp',
          (tester) async {
            final app = await _start(tester, Size(width, 800));
            useTextScale(tester, scale);
            await _add(
              app,
              (id) => [
                _series('Alpha', instance: id),
                _series('Beta', instance: id, id: 2, state: ItemState.missing),
              ],
            );
            final profile = await app.activeProfile;
            await app.services.preferences.saveView(
              profile,
              MediaKind.series,
              LibraryView(layout: layout),
            );
            await app.services.preferences.saveLibraryDisplays(
              profile,
              MediaKind.series,
              const LibraryDisplays().replacing(layout, _everything),
            );
            final semantics = tester.ensureSemantics();

            await openLibrary(tester, app);
            await pumpSome(tester);

            expect(find.byTooltip('Search for Alpha'), findsOneWidget);
            await expectAccessibleThroughout(tester);
            semantics.dispose();
            await app.stop(tester);
          },
        );
      }
    }
  });

  group('the display options sheet', () {
    for (final layout in LibraryLayout.values) {
      for (final (width, scale) in [
        (narrowWidth, largestTextScale),
        (412.0, 1.0),
      ]) {
        testWidgets(
          'is accessible for ${layout.name} at $scale x text on $width dp',
          (tester) async {
            final app = await _start(tester, Size(width, 700));
            useTextScale(tester, scale);
            await _add(app, (id) => [_series('Alpha', instance: id)]);
            await app.services.preferences.saveView(
              await app.activeProfile,
              MediaKind.series,
              LibraryView(layout: layout),
            );
            final semantics = tester.ensureSemantics();
            await openLibrary(tester, app);
            await pumpSome(tester);

            await _openOptions(tester);

            expect(
              find.text(
                'Display options, ${switch (layout) {
                  LibraryLayout.grid => 'Grid',
                  LibraryLayout.list => 'List',
                  LibraryLayout.overview => 'Overview',
                }} view',
              ),
              findsOneWidget,
            );
            await expectAccessibleThroughout(
              tester,
              scrollable: find.descendant(
                of: find.byType(BottomSheet),
                matching: find.byType(Scrollable),
              ),
            );
            semantics.dispose();
            await app.stop(tester);
          },
        );
      }
    }
  });

  group('the overview row', () {
    for (final (scale, width) in [(1.0, 412.0), (largestTextScale, 320.0)]) {
      testWidgets('keeps every fact whole at $scale x text on $width dp, '
          'and the row grows', (tester) async {
        useScreenSize(tester, width, 1200);
        useTextScale(tester, scale);
        await tester.pumpWidget(
          _app(ListView(children: [_overviewTile(display: _everything)])),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final height = tester.getSize(find.byType(LibraryOverviewTile)).height;
        final truncated = [
          for (final element in find.byType(Text).evaluate())
            if ((element.renderObject! as RenderParagraph).didExceedMaxLines)
              (element.widget as Text).data,
        ];
        expect(truncated, [_plot]);
        expect(
          height,
          greaterThanOrEqualTo(
            LibraryOverviewTile.posterWidth(PosterSize.large) * 1.5,
          ),
        );
        if (scale > 1) {
          useTextScale(tester, 1.0);
          await tester.pumpAndSettle();
          expect(
            height,
            greaterThan(
              tester.getSize(find.byType(LibraryOverviewTile)).height,
            ),
          );
        }
      });
    }

    for (final (mode, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final (width, scale) in [
        (narrowWidth, largestTextScale),
        (412.0, 1.0),
      ]) {
        for (final state in [
          ItemState.downloaded,
          ItemState.missing,
          ItemState.unmonitored,
        ]) {
          testWidgets(
            'is accessible with everything on in $state at $scale x text on '
            '$width dp, $mode',
            (tester) async {
              final semantics = tester.ensureSemantics();
              useScreenSize(tester, width, 900);
              useTextScale(tester, scale);
              await tester.pumpWidget(
                _app(
                  theme: theme,
                  ListView(
                    children: [
                      _overviewTile(
                        display: _everything,
                        series: _series(
                          'Alpha',
                          state: state,
                          monitored: state != ItemState.unmonitored,
                        ),
                      ),
                      Builder(
                        builder: (context) {
                          final tile = (width - 32) / 2;
                          return SizedBox(
                            width: tile,
                            height: LibraryGridTile.height(
                              context,
                              tile,
                              showsInstance: false,
                              display: _everything,
                            ),
                            child: LibraryGridTile(
                              entry: LibraryEntry(
                                _series('Beta', id: 2, state: state),
                              ),
                              artwork: _NoArtwork(),
                              width: tile,
                              fact: null,
                              display: _everything,
                              names: _names,
                              onTap: () {},
                              onSearch: () {},
                            ),
                          );
                        },
                      ),
                      Builder(
                        builder: (context) => SizedBox(
                          height: LibraryListTile.height(
                            context,
                            display: _everything,
                          ),
                          child: LibraryListTile(
                            entry: LibraryEntry(
                              _series('Gamma', id: 3, state: state),
                            ),
                            artwork: _NoArtwork(),
                            fact: null,
                            display: _everything,
                            names: _names,
                            onTap: () {},
                            onSearch: () {},
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
              await tester.pumpAndSettle();

              expect(tester.takeException(), isNull);
              expect(find.byTooltip('Search for Alpha'), findsOneWidget);
              await expectAccessibleThroughout(tester, bothThemes: false);
              semantics.dispose();
            },
          );
        }
      }
    }

    testWidgets('names the state with its word as well as its colour', (
      tester,
    ) async {
      useScreenSize(tester, 400, 900);
      await tester.pumpWidget(
        _app(
          ListView(
            children: [
              _overviewTile(
                display: LibraryDisplay.defaultsFor(LibraryLayout.overview),
                series: _series('Alpha', state: ItemState.missing),
              ),
            ],
          ),
        ),
      );

      expect(find.text('Missing'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });
  });

  group('the view button of a library of movies', () {
    testWidgets('offers the grid, the list and the overview', (tester) async {
      usePhone(tester, const Size(400, 800));
      final movies = FakeModule(
        'movies',
        offers: {CapabilityKind.library},
        library: (context) => FakeLibrary(),
      );
      final app = await TestApp.start(tester, modules: [movies]);
      await app.add(movies, 'Films');
      await app.pump(tester);
      await open(tester, 'Library');
      await pumpSome(tester);

      expect(find.byTooltip('Show as list'), findsNothing);
      await tester.tap(find.byTooltip('Layout'));
      await tester.pumpAndSettle();
      for (final label in ['Grid', 'List', 'Overview']) {
        expect(
          find.widgetWithText(CheckedPopupMenuItem<Object>, label),
          findsOneWidget,
          reason: label,
        );
      }
      expect(find.text('Display options'), findsOneWidget);
      expect(find.text('Colour key'), findsOneWidget);
      await app.stop(tester);
    });
  });
}
