library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/library/library_details.dart';
import 'package:arr_client/features/library/library_display_data.dart';
import 'package:arr_client/features/library/library_display_sheet.dart';
import 'package:arr_client/features/library/library_downloads.dart';
import 'package:arr_client/features/library/library_legend_sheet.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/navigation_test.dart' show usePhone;
import '../../app/support.dart';
import '../activity/queue/support.dart';
import 'library_screen_test.dart' show openLibrary, pumpSome;

ItemRef _ref(int id, {String instance = 'x'}) =>
    ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id);

Series _series(
  String title, {
  String instance = 'x',
  int id = 1,
  int files = 5,
  int episodes = 10,
  bool monitored = true,
  SeriesStatus status = SeriesStatus.continuing,
  int size = 0,
}) => Series(
  ref: _ref(id, instance: instance),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: monitored,
  state: ItemState.partial,
  status: status,
  episodeFileCount: files,
  episodeCount: episodes,
  totalEpisodeCount: episodes,
  sizeOnDisk: size,
);

QueueItem _queued(
  int id, {
  ItemRef? series,
  int? episode,
  TrackedState state = TrackedState.downloading,
}) => QueueItem(
  id: id,
  title: 'Release $id',
  status: QueueStatus.downloading,
  trackedState: state,
  severity: QueueSeverity.ok,
  progress: 0.5,
  sizeLeft: 10,
  protocol: DownloadProtocol.torrent,
  parent: series,
  itemRef: episode == null
      ? null
      : ItemRef(
          instanceId: series?.instanceId ?? 'x',
          kind: MediaKind.episode,
          remoteId: episode,
        ),
);

class _Displays extends LibraryDisplayNotifier {
  _Displays(super.kind);

  @override
  LibraryDisplays build() => const LibraryDisplays();
}

final _shows = <String, FakeLibrary>{};

class _Shows extends FakeModule {
  _Shows(this.queues)
    : super(
        'shows',
        offers: {CapabilityKind.library, CapabilityKind.queue},
        itemKind: MediaKind.series,
        category: ModuleCategory.series,
        library: (context) => _shows[context.instance.name]!,
      );

  final Map<String, FakeQueue> queues;

  @override
  T? capability<T extends Capability>(InstanceContext context) =>
      T == QueueProvider
      ? queues.putIfAbsent(context.instance.name, FakeQueue.new) as T?
      : super.capability<T>(context);
}

Widget _app(Widget body, {bool trueBlack = false}) => MaterialApp(
  theme: ArrTheme.light(),
  darkTheme: ArrTheme.dark(trueBlack: trueBlack),
  themeMode: trueBlack ? ThemeMode.dark : ThemeMode.system,
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: body),
);

void main() {
  group('the state of a progress bar', () {
    ItemState kind({
      int files = 5,
      int episodes = 10,
      int downloading = 0,
      bool monitored = true,
    }) => progressStateOf(
      files: files,
      episodes: episodes,
      downloading: downloading,
      monitored: monitored,
    );

    test('is downloaded when every episode has a file', () {
      expect(kind(files: 10), ItemState.downloaded);
      expect(kind(files: 10, monitored: false), ItemState.downloaded);
    });

    test('is missing when it is monitored and incomplete', () {
      expect(kind(), ItemState.missing);
    });

    test('is unmonitored when it is not monitored and incomplete', () {
      expect(kind(monitored: false), ItemState.unmonitored);
    });

    test('is downloading whenever something is downloading', () {
      expect(kind(downloading: 2), ItemState.downloading);
      expect(kind(files: 10, downloading: 1), ItemState.downloading);
      expect(kind(monitored: false, downloading: 1), ItemState.downloading);
    });

    test('is downloaded for a series with no episodes', () {
      expect(kind(files: 0, episodes: 0), ItemState.downloaded);
    });

    test('takes its state from the series', () {
      final ended = _series('A', files: 10, status: SeriesStatus.ended);
      final continuing = _series('B', files: 10);
      expect(progressOf(ended)?.state, ItemState.downloaded);
      expect(progressOf(continuing)?.state, ItemState.downloaded);
      expect(progressOf(_series('C'))?.state, ItemState.missing);
      expect(
        progressOf(_series('D', monitored: false))?.state,
        ItemState.unmonitored,
      );
      expect(progressOf(_series('E'), 2)?.state, ItemState.downloading);
    });
  });

  group('the percent of a progress bar', () {
    test('floors, and keeps 0 and 100 for none and all', () {
      expect(progressPercent(1, 3), 33);
      expect(progressPercent(2, 3), 66);
      expect(progressPercent(299, 300), 99);
      expect(progressPercent(1, 1000), 1);
      expect(progressPercent(0, 10), 0);
      expect(progressPercent(10, 10), 100);
      expect(progressPercent(0, 0), 100);
    });
  });

  group('the downloads of a series', () {
    test('count the distinct episodes that are being downloaded', () {
      final a = _ref(1);
      final b = _ref(2);
      final downloads = SeriesDownloads.of([
        _queued(1, series: a, episode: 11),
        _queued(2, series: a, episode: 11),
        _queued(3, series: a, episode: 12),
        _queued(4, series: b, episode: 21),
        _queued(5, series: b, episode: 22, state: TrackedState.imported),
        _queued(6, series: b, episode: 23, state: TrackedState.failed),
        _queued(7),
      ]);
      expect(downloads.of(a), 2);
      expect(downloads.of(b), 1);
      expect(downloads.of(_ref(3)), 0);
    });

    test('are equal when they hold the same counts', () {
      final a = SeriesDownloads.of([_queued(1, series: _ref(1), episode: 1)]);
      final b = SeriesDownloads.of([_queued(9, series: _ref(1), episode: 1)]);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(const SeriesDownloads()));
    });
  });

  group('the summary of a library', () {
    test('adds up the series, their status, episodes, files and size', () {
      final summary = LibrarySummary.of([
        _series('A', files: 10, status: SeriesStatus.ended, size: 100),
        _series('B', id: 2, monitored: false, size: 50),
        _series('C', id: 3, episodes: 4, files: 1),
      ]);
      expect(summary.series, 3);
      expect(summary.ended, 1);
      expect(summary.continuing, 2);
      expect(summary.monitored, 2);
      expect(summary.unmonitored, 1);
      expect(summary.episodes, 24);
      expect(summary.files, 16);
      expect(summary.bytes, 150);
    });

    test('is empty for no series', () {
      final summary = LibrarySummary.of(const []);
      expect(summary.series, 0);
      expect(summary.unmonitored, 0);
    });
  });

  group('the progress on a poster', () {
    for (final trueBlack in [false, true]) {
      testWidgets('says the count and is readable at 200% text on 320 dp'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        useScreenSize(tester, narrowWidth, 400);
        useTextScale(tester, largestTextScale);
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(
          _app(
            const Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: 120,
                child: PosterProgress(
                  fact: TileProgress(
                    files: 9,
                    episodes: 10,
                    downloading: 2,
                    state: ItemState.downloading,
                  ),
                ),
              ),
            ),
            trueBlack: trueBlack,
          ),
        );

        expect(find.text('9+2/10'), findsOneWidget);
        expect(find.byIcon(Icons.downloading), findsOneWidget);
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
        semantics.dispose();
      });
    }

    testWidgets('shows only the files when nothing is downloading', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const PosterProgress(
            fact: TileProgress(
              files: 9,
              episodes: 10,
              downloading: 0,
              state: ItemState.missing,
            ),
          ),
        ),
      );
      expect(find.text('9/10'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });
  });

  group('the display options sheet', () {
    Future<void> openSheet(WidgetTester tester, MediaKind kind) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            libraryDisplayProvider(kind).overrideWith(() => _Displays(kind)),
          ],
          child: _app(
            LibraryDisplaySheet(kind: kind, layout: LibraryLayout.grid),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('offers the progress bar for series', (tester) async {
      await openSheet(tester, MediaKind.series);
      expect(find.text('Show detailed progress bar'), findsOneWidget);
      expect(find.text('Show title'), findsOneWidget);
    });

    testWidgets('does not offer the progress bar for movies', (tester) async {
      await openSheet(tester, MediaKind.movie);
      expect(find.text('Show detailed progress bar'), findsNothing);
      expect(find.text('Show title'), findsOneWidget);
    });
  });

  group('the library screen of series', () {
    late Map<String, FakeQueue> queues;
    late _Shows module;

    setUp(() {
      _shows.clear();
      queues = {};
      module = _Shows(queues);
    });

    Future<(TestApp, String)> start(
      WidgetTester tester,
      Size size, {
      List<Series> Function(String id)? items,
    }) async {
      usePhone(tester, size);
      final app = await TestApp.start(tester, modules: [module]);
      final library = FakeLibrary(itemKind: MediaKind.series);
      _shows['Shows'] = library;
      final id = await app.add(module, 'Shows');
      library.items =
          items?.call(id) ??
          [
            _series('Alpha', instance: id),
            _series('Beta', instance: id, id: 2, files: 10, monitored: false),
            _series('Gamma', instance: id, id: 3, monitored: false, size: 2048),
          ];
      return (app, id);
    }

    List<Series> mixed(String id) => [
      _series('Alpha', instance: id),
      _series(
        'Beta',
        instance: id,
        id: 2,
        files: 10,
        status: SeriesStatus.ended,
      ),
      _series('Gamma', instance: id, id: 3, status: SeriesStatus.upcoming),
      _series('Delta', instance: id, id: 4, status: SeriesStatus.unknown),
    ];

    for (final layout in LibraryLayout.values) {
      for (final (width, scale) in [(320.0, 2.0), (412.0, 1.0)]) {
        testWidgets('names whether a series continues or ended in the '
            '${layout.name} at $scale x on $width dp', (tester) async {
          final roomy = width >= 400;
          final (app, _) = await start(
            tester,
            Size(width, 900),
            items: (id) => mixed(id).take(roomy ? 4 : 2).toList(),
          );
          useTextScale(tester, scale);
          if (layout != LibraryLayout.grid) {
            await app.services.preferences.saveView(
              await app.activeProfile,
              MediaKind.series,
              LibraryView(layout: layout),
            );
          }
          final semantics = tester.ensureSemantics();
          await openLibrary(tester, app);
          await pumpSome(tester);

          expect(find.text('Continuing'), findsOneWidget);
          expect(find.text('Ended'), findsOneWidget);
          expect(find.text('Upcoming'), roomy ? findsOneWidget : findsNothing);
          expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);
          expect(find.byIcon(Icons.stop_circle_outlined), findsOneWidget);
          expect(
            find.bySemanticsLabel(RegExp(r'Alpha.*Series status: Continuing')),
            findsOneWidget,
          );
          expect(
            find.bySemanticsLabel(RegExp(r'Beta.*Series status: Ended')),
            findsOneWidget,
          );
          expect(
            find.bySemanticsLabel(RegExp(r'Delta(?!.*Series status)')),
            roomy ? findsOneWidget : findsNothing,
          );
          expect(tester.takeException(), isNull);
          await expectAccessibleThroughout(tester);
          semantics.dispose();
          await app.stop(tester);
        });
      }
    }

    testWidgets('shows the count and the state on every poster', (
      tester,
    ) async {
      final (app, _) = await start(tester, const Size(400, 800));
      final semantics = tester.ensureSemantics();

      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(find.text('5/10'), findsNWidgets(2));
      expect(find.text('10/10'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          RegExp(r'^Alpha, Partly downloaded.*50% \(5 of 10'),
        ),
        findsOneWidget,
      );
      semantics.dispose();
      await app.stop(tester);
    });

    testWidgets('adds the episodes in the queue to the count', (tester) async {
      final (app, id) = await start(tester, const Size(400, 800));
      final series = _ref(1, instance: id);
      module.queues.putIfAbsent('Shows', FakeQueue.new).items = [
        _queued(1, series: series, episode: 11),
        _queued(2, series: series, episode: 12),
      ];
      final semantics = tester.ensureSemantics();

      await openLibrary(tester, app);
      await pumpSome(tester);
      await tester.pump(const Duration(seconds: 5));
      await pumpSome(tester);

      expect(find.text('5+2/10'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'Alpha.*2 downloading')),
        findsOneWidget,
      );
      semantics.dispose();
      await app.stop(tester);
    });

    testWidgets('keeps the list when the queue cannot be read', (tester) async {
      final (app, _) = await start(tester, const Size(400, 800));
      module.queues.putIfAbsent('Shows', FakeQueue.new).failure =
          const Unreachable();

      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(find.text('5/10'), findsNWidgets(2));
      await app.stop(tester);
    });

    testWidgets('hides the bar when the option is off', (tester) async {
      final (app, _) = await start(tester, const Size(400, 800));
      await app.services.preferences.saveLibraryDisplays(
        await app.activeProfile,
        MediaKind.series,
        const LibraryDisplays().replacing(
          LibraryLayout.grid,
          const LibraryDisplay(shown: {LibraryDetail.title}),
        ),
      );

      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(find.text('5/10'), findsNothing);
      await app.stop(tester);
    });

    for (final (width, scale) in [(320.0, 2.0), (412.0, 1.0)]) {
      testWidgets(
        'opens the colour key from the menu at $scale x on $width dp',
        (tester) async {
          final (app, _) = await start(tester, Size(width, 900));
          useTextScale(tester, scale);
          final semantics = tester.ensureSemantics();
          await openLibrary(tester, app);
          await pumpSome(tester);

          await tester.tap(find.byTooltip('Layout'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Colour key'));
          await tester.pumpAndSettle();

          for (final word in [
            'Missing',
            'Downloading',
            'Downloaded',
            'Unmonitored',
            'On air now',
            'New',
            'About this library',
          ]) {
            await tester.scrollUntilVisible(
              find.text(word).first,
              100,
              scrollable: find.byType(Scrollable).last,
            );
            expect(find.text(word), findsWidgets);
          }
          await tester.scrollUntilVisible(
            find.text('Size on disk'),
            100,
            scrollable: find.byType(Scrollable).last,
          );
          expect(find.text('Close'), findsOneWidget);
          expect(tester.getSize(find.text('Close')).height, greaterThan(0));
          await expectAccessibleThroughout(tester);
          semantics.dispose();
          await app.stop(tester);
        },
      );
    }

    testWidgets('has an accessible colour key in true black at 200% text', (
      tester,
    ) async {
      final (app, _) = await start(tester, const Size(320, 900));
      useTextScale(tester, largestTextScale);
      await app.services.preferences.setThemeMode(AppThemeMode.dark);
      await app.services.preferences.setTrueBlack(true);
      final semantics = tester.ensureSemantics();
      await openLibrary(tester, app);
      await pumpSome(tester);

      await tester.tap(find.byTooltip('Layout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Colour key'));
      await tester.pumpAndSettle();

      expect(find.text('About this library'), findsOneWidget);
      await expectAccessibleThroughout(tester, bothThemes: false);
      semantics.dispose();
      await app.stop(tester);
    });

    testWidgets('counts the series of the services shown in the colour key', (
      tester,
    ) async {
      final (app, _) = await start(tester, const Size(400, 1200));
      final semantics = tester.ensureSemantics();
      await openLibrary(tester, app);
      await pumpSome(tester);

      await tester.tap(find.byTooltip('Layout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Colour key'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Series: 3'), findsOneWidget);
      expect(find.bySemanticsLabel('Monitored: 1'), findsOneWidget);
      expect(find.bySemanticsLabel('Unmonitored: 2'), findsOneWidget);
      expect(find.bySemanticsLabel('Episodes: 30'), findsOneWidget);
      expect(find.bySemanticsLabel('Episode files: 20'), findsOneWidget);
      semantics.dispose();
      await app.stop(tester);
    });
  });
}
