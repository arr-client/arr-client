library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/library/library_request.dart';
import 'package:arr_client/features/statistics/statistics_screen.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart';

final noon = DateTime(2026, 11, 26, 12);

class StatsServer {
  StatsServer({MediaKind kind = MediaKind.series, OrderedLibrary? library})
    : library = library ?? OrderedLibrary(itemKind: kind);

  final OrderedLibrary library;
  final aired = <CalendarEvent>[];
  final history = <HistoryEvent>[];

  ServiceFailure? calendarFailure;
  ServiceFailure? historyFailure;

  var calendarReads = 0;
  var historyReads = 0;
  DateTime? calendarFrom;
  DateTime? calendarTo;
  DateTime? historySince;
}

class OrderedLibrary extends FakeLibrary implements LibraryOrdering {
  OrderedLibrary({super.itemKind});

  late Set<String> facets = itemKind == MediaKind.author
      ? {}
      : {
          facetStatus,
          facetSeriesType,
          facetNetwork,
          facetGenre,
          facetStudio,
          facetMovieStatus,
          facetArtistType,
        };

  @override
  List<String> get facetFields => [...facets];

  @override
  List<String> get quickFilters =>
      itemKind == MediaKind.author ? const [] : const ['missing', 'downloaded'];
}

class _Calendar implements CalendarProvider {
  _Calendar(this.server);

  final StatsServer server;

  @override
  ServiceResult<List<CalendarEvent>> events(
    DateTime from,
    DateTime to, {
    bool unmonitored = false,
  }) async {
    server.calendarReads++;
    server.calendarFrom = from;
    server.calendarTo = to;
    final failure = server.calendarFailure;
    return failure == null ? Ok(server.aired) : Err(failure);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _History implements HistoryProvider {
  _History(this.server);

  final StatsServer server;

  @override
  ServiceResult<List<HistoryEvent>> importsSince(DateTime since) async {
    server.historyReads++;
    server.historySince = since;
    final failure = server.historyFailure;
    return failure == null ? Ok(server.history) : Err(failure);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class StatsModule extends FakeModule {
  StatsModule(
    this.server, {
    bool movies = false,
    bool music = false,
    bool books = false,
    bool wanted = false,
  }) : super(
         books
             ? 'reads'
             : music
             ? 'tunes'
             : movies
             ? 'films'
             : 'shows',
         itemKind: books
             ? MediaKind.author
             : music
             ? MediaKind.artist
             : movies
             ? MediaKind.movie
             : MediaKind.series,
         category: books
             ? ModuleCategory.books
             : music
             ? ModuleCategory.music
             : movies
             ? ModuleCategory.movies
             : ModuleCategory.series,
         offers: {
           CapabilityKind.library,
           if (wanted) CapabilityKind.wanted,
           if (!movies && !music && !books) ...{
             CapabilityKind.calendar,
             CapabilityKind.history,
           },
         },
       );

  final StatsServer server;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LibraryProvider) => server.library,
      const (CalendarProvider) => _Calendar(server),
      const (HistoryProvider) => _History(server),
      _ => null,
    };
    return found as T?;
  }
}

Series show(
  int id, {
  String title = 'Show',
  SeriesStatus status = SeriesStatus.continuing,
  SeriesType type = SeriesType.standard,
  bool monitored = true,
  String? network = 'HBO',
  List<String> genres = const ['Drama'],
  int? profile = 1,
  Set<int> tags = const {},
  int size = 0,
  List<Season> seasons = const [],
  int? files,
  List<MediaImage> images = const [],
  String instance = 'x',
}) => Series(
  images: images,
  ref: ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id),
  title: '$title $id',
  sortTitle: '$title $id',
  monitored: monitored,
  state: ItemState.missing,
  seriesType: type,
  status: status,
  network: network,
  genres: genres,
  qualityProfileId: profile,
  tagIds: tags,
  sizeOnDisk: size,
  seasons: seasons,
  episodeFileCount:
      files ?? seasons.fold(0, (sum, season) => sum + season.episodeFileCount),
);

CalendarEvent aired(DateTime at, {int id = 1, bool hasFile = false}) =>
    CalendarEvent(
      itemRef: ItemRef(instanceId: 'x', kind: MediaKind.episode, remoteId: id),
      title: 'Episode $id',
      date: at.toUtc(),
      dateKind: CalendarDateKind.airDate,
      state: hasFile ? ItemState.downloaded : ItemState.missing,
      slot: EpisodeSlot(
        hasFile: hasFile,
        downloading: false,
        monitored: true,
        runtime: const Duration(minutes: 30),
      ),
    );

HistoryEvent imported(DateTime at, {int id = 1, String? size}) => HistoryEvent(
  id: id,
  eventType: HistoryEventType.imported,
  date: at.toUtc(),
  sourceTitle: 'Release $id',
  details: {'size': ?size},
);

class StatsHarness {
  StatsHarness._(this.app, this.server, this.id);

  final TestApp app;
  final StatsServer server;
  final String id;

  DateTime now = noon;

  static Future<StatsHarness> start(
    WidgetTester tester, {
    Size size = const Size(400, 4000),
    bool movies = false,
    bool music = false,
    bool books = false,
    bool wanted = false,
    OrderedLibrary? library,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = StatsServer(
      kind: books
          ? MediaKind.author
          : music
          ? MediaKind.artist
          : movies
          ? MediaKind.movie
          : MediaKind.series,
      library: library,
    );
    final module = StatsModule(
      server,
      movies: movies,
      music: music,
      books: books,
      wanted: wanted,
    );
    final app = await TestApp.start(tester, modules: [module]);
    final id = await app.add(
      module,
      books
          ? 'Reads'
          : music
          ? 'Tunes'
          : movies
          ? 'Films'
          : 'Shows',
    );
    return StatsHarness._(app, server, id);
  }

  late final GoRouter router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => StatisticsScreen(instanceId: id),
      ),
      GoRoute(
        path: '/library',
        builder: (context, state) => const Text('library page'),
      ),
      GoRoute(
        path: '/instances/:instance/author/:author',
        builder: (context, state) =>
            Text('author page ${state.pathParameters['author']}'),
      ),
      GoRoute(
        path: '/instances/:instance/series/:series',
        builder: (context, state) =>
            Text('series page ${state.pathParameters['series']}'),
      ),
      GoRoute(
        path: '/more/wanted',
        builder: (context, state) => const Text('wanted page'),
      ),
    ],
  );

  String get location =>
      router.routerDelegate.currentConfiguration.uri.toString();

  LibraryRequest? requested(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
          .read(libraryRequestProvider);

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    bool trueBlack = false,
    bool settled = true,
    List<Override> overrides = const [],
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(app.services),
          clockProvider.overrideWithValue(() => now),
          ...overrides,
        ],
        retry: (_, _) => null,
        child: MaterialApp.router(
          routerConfig: router,
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    );
    await settle(tester);
    if (settled) await tester.pumpAndSettle();
  }

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}

void seedLibrary(StatsHarness harness) {
  harness.server.library
    ..serverOptions = const [
      ServerOption(
        kind: ServerOptionKind.qualityProfile,
        id: 1,
        label: 'HD-1080p',
      ),
      ServerOption(kind: ServerOptionKind.qualityProfile, id: 2, label: 'Any'),
      ServerOption(kind: ServerOptionKind.tag, id: 7, label: 'kids'),
    ]
    ..items = [
      show(
        1,
        tags: {7},
        size: 3 * 1024 * 1024 * 1024,
        seasons: const [
          Season(number: 0, monitored: false, totalEpisodeCount: 2),
          Season(
            number: 1,
            monitored: true,
            episodeCount: 10,
            episodeFileCount: 10,
            totalEpisodeCount: 10,
          ),
          Season(
            number: 2,
            monitored: true,
            episodeCount: 8,
            episodeFileCount: 3,
            totalEpisodeCount: 12,
          ),
        ],
      ),
      show(
        2,
        status: SeriesStatus.ended,
        type: SeriesType.anime,
        network: 'Netflix',
        genres: const ['Drama', 'Anime'],
        profile: 2,
        size: 1024 * 1024 * 1024,
        seasons: const [
          Season(
            number: 1,
            monitored: true,
            episodeCount: 4,
            episodeFileCount: 4,
            totalEpisodeCount: 4,
          ),
        ],
      ),
    ];
}
