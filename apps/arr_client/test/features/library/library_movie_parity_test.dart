library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/library/library_details.dart';
import 'package:arr_client/features/library/library_downloads.dart';
import 'package:arr_client/features/library/library_entry.dart';
import 'package:arr_client/features/library/library_legend_sheet.dart';
import 'package:arr_client/features/library/library_overview_tile.dart';
import 'package:arr_client/features/library/library_tiles.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/navigation_test.dart' show usePhone;
import '../../app/support.dart';
import '../activity/queue/support.dart';
import 'library_screen_test.dart' show openLibrary, pumpSome;
import 'manage_test.dart' show FakeCommands;

const _plot = 'A thief enters the dreams of others to steal their secrets.';

const _options = [
  ServerOption(kind: ServerOptionKind.qualityProfile, id: 2, label: 'HD-1080p'),
  ServerOption(kind: ServerOptionKind.tag, id: 5, label: 'kids'),
  ServerOption(kind: ServerOptionKind.tag, id: 6, label: 'classic'),
];

final _libraries = <String, FakeLibrary>{};
final _commands = <String, FakeCommands>{};
final _queues = <String, FakeQueue>{};

class _Films extends FakeModule {
  _Films()
    : super(
        'films',
        offers: {
          CapabilityKind.library,
          CapabilityKind.command,
          CapabilityKind.queue,
        },
        library: (context) => _libraries[context.instance.name]!,
      );

  @override
  T? capability<T extends Capability>(InstanceContext context) => switch (T) {
    CommandProvider => _commands[context.instance.name] as T?,
    QueueProvider =>
      _queues.putIfAbsent(context.instance.name, FakeQueue.new) as T?,
    _ => super.capability<T>(context),
  };
}

final _module = _Films();

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

ItemRef _ref(int id, {String instance = 'x'}) =>
    ItemRef(instanceId: instance, kind: MediaKind.movie, remoteId: id);

Movie _movie(
  String title, {
  String instance = 'x',
  int id = 1,
  ItemState state = ItemState.downloaded,
  bool monitored = true,
  int size = 4 * 1024 * 1024 * 1024,
  bool facts = true,
  bool belowCutoff = false,
  bool withFile = false,
}) => Movie(
  hasFile: withFile || belowCutoff,
  file: withFile || belowCutoff
      ? MediaFile(
          id: id,
          path: '/movies/$title.mkv',
          size: size,
          qualityCutoffNotMet: belowCutoff,
        )
      : null,
  ref: _ref(id, instance: instance),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: monitored,
  state: state,
  year: 2010,
  overview: _plot,
  qualityProfileId: 2,
  tagIds: const {5, 6},
  path: '/movies/$title (2010)',
  sizeOnDisk: size,
  runtime: facts ? const Duration(minutes: 135) : null,
  certification: facts ? 'PG-13' : null,
  ratings: facts
      ? const [
          Rating(source: 'imdb', value: 0),
          Rating(source: 'tmdb', value: 8.37),
        ]
      : const [],
  inCinemas: facts ? DateTime.utc(2010, 7, 16) : null,
  digitalRelease: facts ? DateTime.utc(2010, 11, 12) : null,
  physicalRelease: facts ? DateTime.utc(2010, 12, 7) : null,
);

QueueItem _queued(
  int id,
  ItemRef? movie, {
  int size = 1000,
  int left = 400,
  TrackedState state = TrackedState.downloading,
}) => QueueItem(
  id: id,
  title: 'Release $id',
  status: QueueStatus.downloading,
  trackedState: state,
  severity: QueueSeverity.ok,
  progress: QueueItem.progressFrom(size: size, sizeLeft: left),
  size: size,
  sizeLeft: left,
  protocol: DownloadProtocol.torrent,
  itemRef: movie,
);

Future<TestApp> _start(WidgetTester tester, [Size? size]) async {
  usePhone(tester, size ?? const Size(400, 900));
  _libraries.clear();
  _commands.clear();
  _queues.clear();
  return TestApp.start(tester, modules: [_module]);
}

Future<String> _add(TestApp app, List<Movie> Function(String id) items) async {
  final library = FakeLibrary(serverOptions: _options);
  _libraries['Films'] = library;
  _commands['Films'] = FakeCommands();
  final id = await app.add(_module, 'Films');
  library.items = items(id);
  return id;
}

Future<void> _layout(TestApp app, LibraryLayout layout) async =>
    app.services.preferences.saveView(
      await app.activeProfile,
      MediaKind.movie,
      LibraryView(layout: layout),
    );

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

Future<void> _show(
  TestApp app,
  LibraryLayout layout,
  Set<LibraryDetail> details,
) async {
  final profile = await app.activeProfile;
  final saved = await app.services.preferences.libraryDisplays(
    profile,
    MediaKind.movie,
  );
  await app.services.preferences.saveLibraryDisplays(
    profile,
    MediaKind.movie,
    saved.replacing(layout, LibraryDisplay(shown: details)),
  );
}

Future<void> _openKey(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Layout'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Colour key'));
  await tester.pumpAndSettle();
}

Widget _app(Widget body) => MaterialApp(
  theme: ArrTheme.light(),
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: body),
);

void main() {
  group('the downloads of a movie', () {
    test('add up the size of every release that is downloading', () {
      final a = _ref(1);
      final b = _ref(2);
      final downloads = MovieDownloads.of([
        _queued(1, a),
        _queued(2, a, size: 1000, left: 0),
        _queued(3, b, size: 400, left: 300),
        _queued(4, _ref(3), state: TrackedState.imported),
        _queued(5, _ref(4), state: TrackedState.failed),
        _queued(6, null),
        _queued(
          7,
          ItemRef(instanceId: 'x', kind: MediaKind.episode, remoteId: 9),
        ),
      ]);
      expect(downloads.of(a)?.percent, 80);
      expect(downloads.of(b)?.percent, 25);
      expect(downloads.of(_ref(3)), isNull);
      expect(downloads.of(_ref(4))?.effect, QueueEffect.needsAttention);
      expect(downloads.of(_ref(4))?.isDownloading, isFalse);
      expect(downloads.downloads, hasLength(3));
      expect(downloads.hasProgress, isTrue);
    });

    test('read a failed release beside a transfer as the transfer, like the '
        'adapters do', () {
      final movie = _ref(1);
      final queue = [
        _queued(1, movie, state: TrackedState.failed),
        _queued(2, movie, size: 1000, left: 500),
      ];

      final download = MovieDownloads.of(queue).of(movie)!;

      expect(download.effect, QueueEffect.ofAll(queue));
      expect(download.effect, QueueEffect.downloading);
      expect(download.percent, 50);
      expect(tileState(_movie('A'), download), ItemState.downloading);
    });

    test('read a failed release alone as needing attention, with no '
        'percent', () {
      final movie = _ref(1);
      final queue = [_queued(1, movie, state: TrackedState.failed)];

      final download = MovieDownloads.of(queue).of(movie)!;

      expect(download.effect, QueueEffect.needsAttention);
      expect(
        tileState(_movie('A', state: ItemState.missing), download),
        ItemState.needsAttention,
      );
      expect(progressOf(_movie('A'), 0, download), isNull);
    });

    test('take the state of a movie that has a file from its downloads', () {
      final movie = _ref(1);
      final have = _movie('A');
      final transfer = MovieDownloads.of([_queued(1, movie)]).of(movie);
      final failed = MovieDownloads.of([
        _queued(1, movie, state: TrackedState.failed),
      ]).of(movie);
      final imported = MovieDownloads.of([
        _queued(1, movie, state: TrackedState.imported),
      ]).of(movie);

      expect(tileState(have, null), ItemState.downloaded);
      expect(tileState(have, transfer), ItemState.downloading);
      expect(tileState(have, failed), ItemState.needsAttention);
      expect(tileState(have, imported), ItemState.downloaded);
    });

    test('count only the entries of the same movie in the same instance', () {
      final here = _ref(1, instance: 'x');
      final there = _ref(1, instance: 'y');
      final downloads = MovieDownloads.of([
        _queued(1, here, size: 1000, left: 500),
        _queued(2, there, size: 1000, left: 900),
      ]);

      expect(downloads.of(here)?.percent, 50);
      expect(downloads.of(there)?.percent, 10);
      expect(downloads.of(_ref(1, instance: 'z')), isNull);
      expect(MovieDownloads.of([_queued(1, there)]).of(here), isNull);
    });

    test('keep a movie with an unknown size at none', () {
      final downloads = MovieDownloads.of([
        _queued(1, _ref(1), size: 0, left: 0),
      ]);
      expect(downloads.of(_ref(1))?.percent, 0);
    });

    test('are equal when they hold the same percents', () {
      final a = MovieDownloads.of([_queued(1, _ref(1))]);
      final b = MovieDownloads.of([_queued(9, _ref(1))]);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(const MovieDownloads()));
      expect(const MovieDownloads().hasProgress, isFalse);
      expect(a.hasProgress, isTrue);
    });
  });

  group('the summary of the movies', () {
    test('counts the movies by state and adds up their size', () {
      final summary = MovieSummary.of([
        _movie('A', size: 100),
        _movie('B', id: 2, state: ItemState.missing, size: 0),
        _movie('C', id: 3, state: ItemState.downloading, size: 0),
        _movie('D', id: 4, monitored: false, state: ItemState.unmonitored),
        _movie('E', id: 5, state: ItemState.missing, size: 0),
      ]);
      expect(summary.movies, 5);
      expect(summary.monitored, 4);
      expect(summary.unmonitored, 1);
      expect(summary.missing, 2);
      expect(summary.downloading, 1);
      expect(summary.bytes, 100 + 4 * 1024 * 1024 * 1024);
    });

    test('is empty for no movies', () {
      expect(MovieSummary.of(const []).movies, 0);
    });
  });

  group('the facts of a movie', () {
    test('take the first rating that has a value', () {
      expect(ratingText(_movie('A')), 'TMDb 8.4');
      expect(ratingText(_movie('A', facts: false)), isNull);
    });

    test('write a whole number for the critics', () {
      final movie = Movie(
        ref: _ref(1),
        title: 'A',
        sortTitle: 'a',
        monitored: true,
        state: ItemState.downloaded,
        ratings: const [Rating(source: 'rottenTomatoes', value: 91)],
      );
      expect(ratingText(movie), 'Rotten Tomatoes 91');
    });

    test('are a progress that knows it is a download', () {
      final progress = progressOf(
        _movie('A'),
        0,
        const MovieDownload(effect: QueueEffect.downloading, percent: 42),
      );
      expect(progress?.percent, 42);
      expect(progress?.isMovie, isTrue);
      expect(progress?.state, ItemState.downloading);
      expect(progressOf(_movie('A')), isNull);
    });
  });

  group('the library of movies', () {
    Future<(TestApp, String)> start(
      WidgetTester tester, {
      Size? size,
      List<Movie> Function(String id)? items,
    }) async {
      final app = await _start(tester, size);
      final id = await _add(
        app,
        (id) => items?.call(id) ?? [_movie('Inception', instance: id)],
      );
      return (app, id);
    }

    testWidgets('offers the overview and shows the plot', (tester) async {
      final (app, _) = await start(tester);
      await openLibrary(tester, app);
      await _chooseLayout(tester, 'Overview');

      expect(find.text(_plot), findsOneWidget);
      expect(find.text('Inception'), findsOneWidget);
      expect(find.text('2010'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('offers the options that make sense for a movie in the grid', (
      tester,
    ) async {
      final (app, _) = await start(tester);
      await openLibrary(tester, app);
      await _openOptions(tester);

      expect(find.text('Display options, Grid view'), findsOneWidget);
      expect(find.text('Poster size'), findsOneWidget);
      for (final label in [
        'Show title',
        'Show year',
        'Show monitored',
        'Show runtime',
        'Show rating',
        'Show certification',
        'Show in cinemas date',
        'Show digital release date',
        'Show physical release date',
        'Show quality profile',
        'Show size on disk',
        'Show tags',
        'Show search action',
      ]) {
        await tester.ensureVisible(find.text(label));
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Show path'), findsNothing);
      expect(find.text('Show network'), findsNothing);
      expect(find.text('Show season count'), findsNothing);
      expect(find.text('Show detailed progress bar'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('offers the path to read, and no progress bar, in the '
        'overview', (tester) async {
      final (app, _) = await start(tester);
      await openLibrary(tester, app);
      await _chooseLayout(tester, 'Overview');
      await _openOptions(tester);

      expect(find.text('Display options, Overview view'), findsOneWidget);
      expect(find.text('Poster size'), findsOneWidget);
      await tester.ensureVisible(find.text('Show path'));
      expect(find.text('Show path'), findsOneWidget);
      expect(find.text('Show detailed progress bar'), findsNothing);
      expect(find.text('Show previous airing'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('has no poster size in the list', (tester) async {
      final (app, _) = await start(tester);
      await _layout(app, LibraryLayout.list);
      await openLibrary(tester, app);
      await _openOptions(tester);

      expect(find.text('Poster size'), findsNothing);
      expect(find.text('Show runtime'), findsOneWidget);
      expect(find.text('Show title'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('shows the chosen facts under a poster', (tester) async {
      final (app, _) = await start(tester);
      await openLibrary(tester, app);
      await pumpSome(tester);
      expect(find.text('2 h 15 min'), findsNothing);

      await _openOptions(tester);
      for (final label in [
        'Show year',
        'Show runtime',
        'Show rating',
        'Show certification',
        'Show in cinemas date',
        'Show digital release date',
        'Show physical release date',
        'Show quality profile',
        'Show size on disk',
        'Show tags',
        'Show monitored',
      ]) {
        await _toggle(tester, label);
      }
      await _done(tester);

      expect(find.text('2010'), findsOneWidget);
      expect(find.text('2 h 15 min'), findsOneWidget);
      expect(find.text('TMDb 8.4'), findsOneWidget);
      expect(find.text('PG-13'), findsOneWidget);
      expect(find.textContaining('In cinemas'), findsOneWidget);
      expect(find.textContaining('Digital release'), findsOneWidget);
      expect(find.textContaining('Physical release'), findsOneWidget);
      expect(find.text('HD-1080p'), findsOneWidget);
      expect(find.text('4.0 GiB'), findsOneWidget);
      expect(find.text('classic, kids'), findsOneWidget);
      expect(find.text('Monitored'), findsOneWidget);
      expect(find.text('/movies/Inception (2010)'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('says the facts aloud', (tester) async {
      final (app, _) = await start(tester);
      await _show(app, LibraryLayout.grid, {
        LibraryDetail.title,
        LibraryDetail.runtime,
        LibraryDetail.rating,
        LibraryDetail.certification,
        LibraryDetail.digitalRelease,
        LibraryDetail.size,
      });
      final semantics = tester.ensureSemantics();
      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(
        find.bySemanticsLabel(
          RegExp(
            r'Inception.*Runtime 2 h 15 min.*Rating TMDb 8\.4.*'
            r'Certification PG-13.*Digital release.*Size on disk',
          ),
        ),
        findsOneWidget,
      );
      semantics.dispose();
      await app.stop(tester);
    });

    testWidgets('keeps a movie without facts free of empty lines', (
      tester,
    ) async {
      final (app, _) = await start(
        tester,
        items: (id) => [_movie('Plain', instance: id, facts: false)],
      );
      await _show(app, LibraryLayout.list, {
        LibraryDetail.runtime,
        LibraryDetail.rating,
        LibraryDetail.certification,
        LibraryDetail.inCinemas,
      });
      await _layout(app, LibraryLayout.list);
      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(find.text('Plain'), findsOneWidget);
      expect(find.textContaining('min'), findsNothing);
      expect(find.textContaining('In cinemas'), findsNothing);
      expect(tester.takeException(), isNull);
      await app.stop(tester);
    });

    testWidgets('shows the facts of the list and of the overview', (
      tester,
    ) async {
      final (app, _) = await start(tester);
      await _show(app, LibraryLayout.list, {
        LibraryDetail.runtime,
        LibraryDetail.certification,
      });
      await _show(app, LibraryLayout.overview, {
        LibraryDetail.runtime,
        LibraryDetail.path,
        LibraryDetail.size,
      });
      await _layout(app, LibraryLayout.list);
      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(find.textContaining('2 h 15 min'), findsOneWidget);
      expect(find.textContaining('PG-13'), findsOneWidget);

      await _chooseLayout(tester, 'Overview');
      expect(find.text('2 h 15 min'), findsOneWidget);
      expect(find.text('/movies/Inception (2010)'), findsOneWidget);
      expect(find.text('4.0 GiB'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('keeps the choices per profile in the saved view', (
      tester,
    ) async {
      final (app, _) = await start(tester);
      await openLibrary(tester, app);
      await _openOptions(tester);
      await _toggle(tester, 'Show runtime');
      await _toggle(tester, 'Large');
      await _done(tester);

      final profile = await app.activeProfile;
      final saved = await app.services.preferences.libraryDisplays(
        profile,
        MediaKind.movie,
      );
      expect(saved.of(LibraryLayout.grid, kind: MediaKind.movie).shown, {
        LibraryDetail.title,
        LibraryDetail.next,
        LibraryDetail.runtime,
      });
      expect(
        saved.of(LibraryLayout.grid, kind: MediaKind.movie).posterSize,
        PosterSize.large,
      );
      final series = await app.services.preferences.libraryDisplays(
        profile,
        MediaKind.series,
      );
      expect(series, const LibraryDisplays());
      await app.stop(tester);
    });

    testWidgets('puts back the defaults of a movie', (tester) async {
      final (app, _) = await start(tester);
      await openLibrary(tester, app);
      await _openOptions(tester);
      await _toggle(tester, 'Show runtime');
      await _toggle(tester, 'Use the defaults');

      final saved = await app.services.preferences.libraryDisplays(
        await app.activeProfile,
        MediaKind.movie,
      );
      expect(saved, const LibraryDisplays());
      expect(
        saved.of(LibraryLayout.grid, kind: MediaKind.movie),
        LibraryDisplay.defaultsFor(LibraryLayout.grid, kind: MediaKind.movie),
      );
      await app.stop(tester);
    });
  });

  group('the live progress of a downloading movie', () {
    Future<(TestApp, String)> start(
      WidgetTester tester,
      LibraryLayout layout,
    ) async {
      final app = await _start(tester);
      final id = await _add(
        app,
        (id) => [
          _movie('Inception', instance: id, state: ItemState.downloading),
          _movie('Memento', instance: id, id: 2),
        ],
      );
      _queues['Films'] = FakeQueue()
        ..items = [_queued(1, _ref(1, instance: id))];
      await _layout(app, layout);
      return (app, id);
    }

    for (final layout in LibraryLayout.values) {
      testWidgets('shows the percent in the ${layout.name} and moves with the '
          'queue', (tester) async {
        final (app, id) = await start(tester, layout);
        final semantics = tester.ensureSemantics();
        await openLibrary(tester, app);
        await pumpSome(tester);
        await tester.pump(const Duration(seconds: 5));
        await pumpSome(tester);

        final percent = switch (layout) {
          LibraryLayout.grid => find.text('60%'),
          LibraryLayout.list => find.textContaining('60% downloaded'),
          LibraryLayout.overview => find.textContaining('60% downloaded'),
        };
        expect(percent, findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp(r'Inception.*Downloading, 60%')),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(RegExp(r'Memento.*Downloading, ')),
          findsNothing,
        );

        _queues['Films']!.items = [
          _queued(1, _ref(1, instance: id), left: 100),
        ];
        await tester.pump(const Duration(seconds: 31));
        await pumpSome(tester);
        expect(find.textContaining('90%'), findsOneWidget);
        semantics.dispose();
        await app.stop(tester);
      });
    }

    testWidgets('shows no bar for a movie that is not in the queue', (
      tester,
    ) async {
      final app = await _start(tester);
      await _add(
        app,
        (id) => [
          _movie('Inception', instance: id, state: ItemState.downloading),
        ],
      );
      await openLibrary(tester, app);
      await pumpSome(tester);
      await tester.pump(const Duration(seconds: 5));
      await pumpSome(tester);

      expect(find.byType(LinearProgressIndicator), findsNothing);
      await app.stop(tester);
    });

    testWidgets('keeps the library when the queue cannot be read', (
      tester,
    ) async {
      final (app, _) = await start(tester, LibraryLayout.grid);
      _queues['Films']!.failure = const Unreachable();
      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(find.text('Inception'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await app.stop(tester);
    });

    for (final layout in LibraryLayout.values) {
      for (final (width, scale) in [(320.0, 2.0), (412.0, 1.0)]) {
        testWidgets('is accessible in the ${layout.name} at $scale x on '
            '$width dp', (tester) async {
          final app = await _start(tester, Size(width, 900));
          final id = await _add(
            app,
            (id) => [
              _movie('Inception', instance: id, state: ItemState.downloading),
              _movie('Memento', instance: id, id: 2, state: ItemState.missing),
            ],
          );
          _queues['Films'] = FakeQueue()
            ..items = [_queued(1, _ref(1, instance: id))];
          await _layout(app, layout);
          await _show(app, layout, {
            LibraryDetail.title,
            LibraryDetail.monitored,
            LibraryDetail.runtime,
            LibraryDetail.rating,
            LibraryDetail.certification,
            LibraryDetail.digitalRelease,
            LibraryDetail.size,
            LibraryDetail.searchAction,
          });
          useTextScale(tester, scale);
          final semantics = tester.ensureSemantics();
          await openLibrary(tester, app);
          await pumpSome(tester);
          await tester.pump(const Duration(seconds: 5));
          await pumpSome(tester);

          expect(tester.takeException(), isNull);
          await expectAccessibleThroughout(tester);
          semantics.dispose();
          await app.stop(tester);
        });
      }
    }
  });

  group('the search button of a missing movie', () {
    Future<TestApp> start(WidgetTester tester, LibraryLayout layout) async {
      final app = await _start(tester);
      await _add(
        app,
        (id) => [
          _movie('Missing One', instance: id, state: ItemState.missing),
          _movie('Has File', instance: id, id: 2),
          _movie('Not Out', instance: id, id: 3, state: ItemState.unreleased),
          _movie(
            'Unwatched',
            instance: id,
            id: 4,
            monitored: false,
            state: ItemState.unmonitored,
          ),
        ],
      );
      await _layout(app, layout);
      return app;
    }

    for (final layout in LibraryLayout.values) {
      testWidgets('appears only on a missing movie in the ${layout.name} '
          'once it is switched on', (tester) async {
        final app = await start(tester, layout);
        await openLibrary(tester, app);
        await pumpSome(tester);
        expect(find.byTooltip('Search for Missing One'), findsNothing);

        await _openOptions(tester);
        await _toggle(tester, 'Show search action');
        await _done(tester);

        expect(find.byTooltip('Search for Missing One'), findsOneWidget);
        expect(find.byTooltip('Search for Has File'), findsNothing);
        expect(find.byTooltip('Search for Not Out'), findsNothing);
        expect(find.byTooltip('Search for Unwatched'), findsNothing);
        expect(
          tester.getSize(find.byTooltip('Search for Missing One')).shortestSide,
          greaterThanOrEqualTo(48),
        );
        await app.stop(tester);
      });
    }

    for (final layout in LibraryLayout.values) {
      testWidgets('is replaced by the download of a missing movie that has '
          'started downloading since the library was read in the '
          '${layout.name}', (tester) async {
        final app = await _start(tester);
        final id = await _add(
          app,
          (id) => [
            _movie('Missing One', instance: id, state: ItemState.missing),
          ],
        );
        _queues['Films'] = FakeQueue()
          ..items = [_queued(1, _ref(1, instance: id))];
        await _layout(app, layout);
        await _show(app, layout, {LibraryDetail.searchAction});
        final semantics = tester.ensureSemantics();
        await openLibrary(tester, app);
        await pumpSome(tester);
        await tester.pump(const Duration(seconds: 5));
        await pumpSome(tester);

        expect(find.byTooltip('Search for Missing One'), findsNothing);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp(r'Missing One.*Downloading, 60%')),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(RegExp(r'Missing One.*Missing')),
          findsNothing,
        );
        semantics.dispose();
        await app.stop(tester);
      });
    }

    Future<(TestApp, String)> startMissing(WidgetTester tester) async {
      final app = await _start(tester);
      final id = await _add(
        app,
        (id) => [_movie('Missing One', instance: id, state: ItemState.missing)],
      );
      await _layout(app, LibraryLayout.grid);
      await _show(app, LibraryLayout.grid, {LibraryDetail.searchAction});
      return (app, id);
    }

    testWidgets('stays when the queue read failed after it was read', (
      tester,
    ) async {
      final (app, id) = await startMissing(tester);
      _queues['Films'] = FakeQueue()
        ..items = [_queued(1, _ref(1, instance: id))];
      final semantics = tester.ensureSemantics();
      await openLibrary(tester, app);
      await pumpSome(tester);
      await tester.pump(const Duration(seconds: 5));
      await pumpSome(tester);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      _queues['Films']!.failure = const Unreachable();
      await tester.pump(const Duration(seconds: 31));
      await pumpSome(tester);

      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byTooltip('Search for Missing One'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'Missing One.*Downloading')),
        findsNothing,
      );
      semantics.dispose();
      await app.stop(tester);
    });

    testWidgets('is replaced by Needs attention for a failed release and by '
        'Downloading when a transfer is beside it', (tester) async {
      final (app, id) = await startMissing(tester);
      _queues['Films'] = FakeQueue()
        ..items = [
          _queued(1, _ref(1, instance: id), state: TrackedState.failed),
        ];
      final semantics = tester.ensureSemantics();
      await openLibrary(tester, app);
      await pumpSome(tester);
      await tester.pump(const Duration(seconds: 5));
      await pumpSome(tester);

      expect(find.byTooltip('Search for Missing One'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp(r'Missing One.*Needs attention')),
        findsOneWidget,
      );

      _queues['Films']!.items = [
        _queued(1, _ref(1, instance: id), state: TrackedState.failed),
        _queued(2, _ref(1, instance: id)),
      ];
      await tester.pump(const Duration(seconds: 31));
      await pumpSome(tester);

      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'Missing One.*Downloading, 60%')),
        findsOneWidget,
      );
      semantics.dispose();
      await app.stop(tester);
    });

    testWidgets('searches after the same confirmation as a search of the '
        'selection', (tester) async {
      final app = await start(tester, LibraryLayout.overview);
      await _show(app, LibraryLayout.overview, {LibraryDetail.searchAction});
      await openLibrary(tester, app);
      await pumpSome(tester);

      await tester.tap(find.byTooltip('Search for Missing One'));
      await tester.pumpAndSettle();
      expect(find.text('Search 1 title?'), findsOneWidget);
      expect(_commands['Films']!.searches, isEmpty);
      await tester.tap(find.text('Search 1 title'));
      await pumpSome(tester);

      expect(_commands['Films']!.searches, hasLength(1));
      expect(_commands['Films']!.searches.single.single.item.remoteId, 1);
      await tester.pump(const Duration(seconds: 3));
      await app.stop(tester);
    });

    testWidgets('does not search when the confirmation is declined', (
      tester,
    ) async {
      final app = await start(tester, LibraryLayout.grid);
      await _show(app, LibraryLayout.grid, {LibraryDetail.searchAction});
      await openLibrary(tester, app);
      await pumpSome(tester);

      await tester.tap(find.byTooltip('Search for Missing One'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await pumpSome(tester);

      expect(_commands['Films']!.searches, isEmpty);
      await app.stop(tester);
    });
  });

  group('the colour key of the movies', () {
    Future<TestApp> start(WidgetTester tester, Size size) async {
      final app = await _start(tester, size);
      await _add(
        app,
        (id) => [
          _movie('A', instance: id),
          _movie('B', instance: id, id: 2, state: ItemState.missing, size: 0),
          _movie('C', instance: id, id: 3, state: ItemState.missing, size: 0),
          _movie(
            'D',
            instance: id,
            id: 4,
            state: ItemState.downloading,
            size: 0,
          ),
          _movie(
            'E',
            instance: id,
            id: 5,
            monitored: false,
            state: ItemState.unmonitored,
            size: 0,
          ),
        ],
      );
      return app;
    }

    for (final (width, scale) in [(320.0, 2.0), (412.0, 1.0)]) {
      testWidgets('names the states of a movie and counts the library at '
          '$scale x on $width dp', (tester) async {
        final app = await start(tester, Size(width, 900));
        useTextScale(tester, scale);
        final semantics = tester.ensureSemantics();
        await openLibrary(tester, app);
        await pumpSome(tester);
        await _openKey(tester);

        for (final word in [
          'Colours of a movie',
          'Missing',
          'Downloading',
          'Downloaded',
          'Needs attention',
          'Unmonitored',
          'Unreleased',
          'About this library',
        ]) {
          await tester.scrollUntilVisible(
            find.text(word).first,
            100,
            scrollable: find.byType(Scrollable).last,
          );
          expect(find.text(word), findsWidgets, reason: word);
        }
        expect(find.text('On air now'), findsNothing);
        expect(find.text('New'), findsNothing);
        expect(find.text('Colours of a series'), findsNothing);
        await tester.scrollUntilVisible(
          find.text('Size on disk'),
          100,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.bySemanticsLabel('Movies: 5'), findsOneWidget);
        expect(find.bySemanticsLabel('Monitored: 4'), findsOneWidget);
        expect(find.bySemanticsLabel('Unmonitored: 1'), findsOneWidget);
        expect(find.bySemanticsLabel('Missing: 2'), findsOneWidget);
        expect(find.bySemanticsLabel('Downloading: 1'), findsOneWidget);
        expect(find.bySemanticsLabel('Size on disk: 4.0 GiB'), findsOneWidget);
        expect(find.text('Episodes'), findsNothing);
        await expectAccessibleThroughout(tester);
        semantics.dispose();
        await app.stop(tester);
      });
    }

    testWidgets('has an accessible colour key in true black at 200% text', (
      tester,
    ) async {
      final app = await start(tester, const Size(320, 900));
      useTextScale(tester, largestTextScale);
      await app.services.preferences.setThemeMode(AppThemeMode.dark);
      await app.services.preferences.setTrueBlack(true);
      final semantics = tester.ensureSemantics();
      await openLibrary(tester, app);
      await pumpSome(tester);
      await _openKey(tester);

      expect(find.text('About this library'), findsOneWidget);
      await expectAccessibleThroughout(tester, bothThemes: false);
      semantics.dispose();
      await app.stop(tester);
    });

    testWidgets('says there are no movies to count', (tester) async {
      final app = await _start(tester);
      await _add(app, (id) => []);
      await openLibrary(tester, app);
      await pumpSome(tester);
      await _openKey(tester);

      await tester.scrollUntilVisible(
        find.text('There are no movies to count yet.'),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('There are no movies to count yet.'), findsOneWidget);
      await app.stop(tester);
    });
  });

  group('a movie below the quality cutoff', () {
    List<Movie> mixed(String id) => [
      _movie('Below', instance: id, belowCutoff: true),
      _movie('Met', instance: id, id: 2, withFile: true),
      _movie(
        'Idle',
        instance: id,
        id: 3,
        monitored: false,
        state: ItemState.unmonitored,
        belowCutoff: true,
      ),
      _movie('Bare', instance: id, id: 4, state: ItemState.missing, size: 0),
    ];

    Future<TestApp> start(
      WidgetTester tester, {
      Size size = const Size(400, 900),
      List<Movie> Function(String id)? items,
    }) async {
      final app = await _start(tester, size);
      await _add(app, items ?? mixed);
      return app;
    }

    test('is counted in the summary, only for a monitored movie with a '
        'file below it', () {
      final movies = [
        _movie('A', belowCutoff: true),
        _movie('B', id: 2, withFile: true),
        _movie('C', id: 3, monitored: false, belowCutoff: true),
        _movie('D', id: 4, state: ItemState.missing, size: 0),
        _movie('E', id: 5, belowCutoff: true),
      ];

      expect(movies.map((movie) => movie.belowCutoff), [
        true,
        false,
        false,
        false,
        true,
      ]);
      expect(MovieSummary.of(movies).belowCutoff, 2);
      expect(MovieSummary.of(const []).belowCutoff, 0);
    });

    for (final (layout, name) in [
      (LibraryLayout.grid, 'the grid'),
      (LibraryLayout.list, 'the list'),
      (LibraryLayout.overview, 'the overview'),
    ]) {
      testWidgets('is marked with an orange icon and the words in $name, '
          'and only there', (tester) async {
        final app = await start(tester);
        await _layout(app, layout);
        final semantics = tester.ensureSemantics();
        await openLibrary(tester, app);
        await pumpSome(tester);

        expect(find.text('Below cutoff'), findsOneWidget);
        expect(find.text('Downloaded'), findsWidgets);
        final icon = tester.widget<Icon>(find.byIcon(Icons.arrow_circle_up));
        expect(icon.color, ItemStateColors.light.needsAttention.accent);
        expect(icon.color, isNot(ItemStateColors.light.downloaded.accent));
        expect(
          find.bySemanticsLabel(RegExp(r'^Below, .*Downloaded.*Below cutoff')),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(RegExp(r'^(Met|Idle|Bare), .*Below cutoff')),
          findsNothing,
        );
        semantics.dispose();
        await app.stop(tester);
      });
    }

    testWidgets('adds no line when no movie is below the cutoff', (
      tester,
    ) async {
      final app = await start(
        tester,
        items: (id) => [
          _movie('Met', instance: id, withFile: true),
          _movie('Bare', instance: id, id: 2, state: ItemState.missing),
        ],
      );
      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(find.text('Below cutoff'), findsNothing);
      expect(find.byIcon(Icons.arrow_circle_up), findsNothing);
      expect(
        tester.getSize(find.byType(LibraryGridTile).first).height,
        LibraryGridTile.height(
          tester.element(find.byType(LibraryGridTile).first),
          tester.getSize(find.byType(LibraryGridTile).first).width,
          showsInstance: false,
          kind: MediaKind.movie,
          display: LibraryDisplay.defaultsFor(
            LibraryLayout.grid,
            kind: MediaKind.movie,
          ),
        ),
      );
      await app.stop(tester);
    });

    testWidgets('shows a placeholder and asks for no picture with artwork '
        'off', (tester) async {
      final app = await start(tester);
      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(find.text('Below cutoff'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      await app.stop(tester);
    });

    testWidgets('is named in the colour key and counted in the summary', (
      tester,
    ) async {
      final app = await start(tester);
      final semantics = tester.ensureSemantics();
      await openLibrary(tester, app);
      await pumpSome(tester);
      await _openKey(tester);

      await tester.scrollUntilVisible(
        find.text('Size on disk'),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Below cutoff'), findsWidgets);
      expect(
        find.text(
          'The movie has a file below the quality cutoff, so the server '
          'will still take an upgrade.',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Below cutoff: 1'), findsOneWidget);
      semantics.dispose();
      await app.stop(tester);
    });

    for (final (mode, trueBlack) in [
      ('light and dark', false),
      ('light and true black', true),
    ]) {
      for (final scale in [for (var step = 4; step <= 12; step++) step / 4]) {
        testWidgets('is accessible in the three tiles at 320 dp, $scale x '
            'text, $mode', (tester) async {
          final semantics = tester.ensureSemantics();
          useScreenSize(tester, 320, 1600);
          useTextScale(tester, scale);
          final movie = _movie('Below', belowCutoff: true);
          await tester.pumpWidget(
            MaterialApp(
              theme: ArrTheme.light(),
              darkTheme: ArrTheme.dark(trueBlack: trueBlack),
              localizationsDelegates: appLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: ListView(
                  children: [
                    LibraryOverviewTile(
                      entry: LibraryEntry(movie),
                      artwork: _NoArtwork(),
                      display: const LibraryDisplay(),
                      names: const LibraryNames(),
                      onTap: () {},
                    ),
                    Builder(
                      builder: (context) => SizedBox(
                        height: LibraryListTile.height(
                          context,
                          showsStatus: true,
                          kind: MediaKind.movie,
                        ),
                        child: LibraryListTile(
                          entry: LibraryEntry(movie),
                          artwork: _NoArtwork(),
                          fact: null,
                          showsStatus: true,
                          onTap: () {},
                        ),
                      ),
                    ),
                    Builder(
                      builder: (context) {
                        const tile = 144.0;
                        return SizedBox(
                          width: tile,
                          height: LibraryGridTile.height(
                            context,
                            tile,
                            showsInstance: false,
                            showsStatus: true,
                            kind: MediaKind.movie,
                          ),
                          child: LibraryGridTile(
                            entry: LibraryEntry(movie),
                            artwork: _NoArtwork(),
                            width: tile,
                            fact: null,
                            showsStatus: true,
                            onTap: () {},
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Below cutoff'), findsNWidgets(3));
          expect(find.byType(Image), findsNothing);
          expect(
            find.bySemanticsLabel(RegExp('Downloaded.*Below cutoff')),
            findsNWidgets(3),
          );
          await expectAccessibleThroughout(tester);
          semantics.dispose();
        });
      }
    }

    testWidgets('keeps a long library lazy', (tester) async {
      final app = await start(
        tester,
        items: (id) => [
          for (var number = 1; number <= 400; number++)
            _movie(
              'Film $number',
              instance: id,
              id: number,
              belowCutoff: number.isOdd,
            ),
        ],
      );
      await openLibrary(tester, app);
      await pumpSome(tester);

      final built = find.byType(LibraryGridTile, skipOffstage: false);
      expect(built, findsWidgets);
      expect(built.evaluate().length, lessThan(100));
      expect(find.text('Below cutoff'), findsWidgets);
      await app.stop(tester);
    });
  });

  group('the progress on a poster of a movie', () {
    testWidgets('says the percent', (tester) async {
      await tester.pumpWidget(
        _app(
          const Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: 120,
              child: PosterProgress(fact: TileProgress.download(42)),
            ),
          ),
        ),
      );
      expect(find.text('42%'), findsOneWidget);
      expect(find.byIcon(Icons.downloading), findsOneWidget);
    });
  });
}
