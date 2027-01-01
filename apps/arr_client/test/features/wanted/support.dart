library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/wanted/wanted_layout.dart';
import 'package:arr_client/features/wanted/wanted_screen.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';

class FakeServer {
  var missing = <List<LibraryItem>>[[]];

  var cutoff = <List<LibraryItem>>[[]];

  int? missingTotal;

  int? cutoffTotal;

  ServiceFailure? failure;

  int? failingPage;

  Completer<void>? held;

  final reads = <int>[];

  final searches = <List<int>>[];

  Result<Command, ServiceFailure> answer = const Ok(
    Command(id: 1, name: 'Search', status: CommandStatus.queued),
  );

  Completer<void>? sending;

  bool controlled = false;

  var sorts = const [
    WantedSort.title,
    WantedSort.airDate,
    WantedSort.lastSearch,
  ];

  var monitorable = const {MediaKind.episode};

  WantedQuery? defaultOrder;

  final queries = <WantedQuery>[];

  final cutoffQueries = <WantedQuery>[];

  final monitoring = <String>[];

  Result<void, ServiceFailure> monitorAnswer = const Ok(null);

  Completer<void>? changing;
}

class _Wanted implements WantedProvider {
  _Wanted(this.server);

  final FakeServer server;

  Future<Result<ResultPage<LibraryItem>, ServiceFailure>> _page(
    List<List<LibraryItem>> pages,
    int page,
    int? total,
  ) async {
    await server.held?.future;
    final failure =
        server.failure ??
        (server.failingPage == page ? const Unreachable() : null);
    if (failure != null) return Err(failure);
    return Ok(
      ResultPage(
        items: pages[page - 1],
        page: page,
        hasMore: page < pages.length,
        total: total,
      ),
    );
  }

  @override
  ServiceResult<ResultPage<LibraryItem>> missing({int page = 1}) {
    server.reads.add(page);
    return _page(server.missing, page, server.missingTotal);
  }

  @override
  ServiceResult<ResultPage<LibraryItem>> cutoffUnmet({int page = 1}) =>
      _page(server.cutoff, page, server.cutoffTotal);
}

class _ControlledWanted extends _Wanted implements WantedControls {
  _ControlledWanted(super.server);

  @override
  List<WantedSort> get sorts => server.sorts;

  @override
  Set<MediaKind> get monitorable => server.monitorable;

  @override
  ServiceResult<ResultPage<LibraryItem>> missingBy(
    WantedQuery query, {
    int page = 1,
  }) {
    server.queries.add(query);
    return missing(page: page);
  }

  @override
  ServiceResult<ResultPage<LibraryItem>> cutoffUnmetBy(
    WantedQuery query, {
    int page = 1,
  }) {
    server.cutoffQueries.add(query);
    return cutoffUnmet(page: page);
  }

  @override
  ServiceResult<void> setMonitored(List<ItemRef> items, bool monitored) async {
    server.monitoring.add(
      '${monitored ? 'monitor' : 'unmonitor'} '
      '${[for (final item in items) item.remoteId].join(',')}',
    );
    await server.changing?.future;
    return server.monitorAnswer;
  }
}

class _OrderedWanted extends _ControlledWanted implements WantedDefaultOrder {
  _OrderedWanted(super.server);

  @override
  WantedQuery get defaultOrder => server.defaultOrder!;
}

class _Commands implements CommandProvider {
  _Commands(this.server);

  final FakeServer server;

  @override
  bool supports(CommandAction action, MediaTarget target) => true;

  @override
  ServiceResult<Command> search(List<MediaTarget> targets) async {
    server.searches.add([for (final target in targets) target.item.remoteId]);
    await server.sending?.future;
    return server.answer;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _WantedModule extends FakeModule {
  _WantedModule({required bool commands, required bool discover})
    : super(
        'wanted',
        offers: {
          CapabilityKind.wanted,
          if (commands) CapabilityKind.command,
          if (discover) ...{CapabilityKind.calendar, CapabilityKind.library},
        },
        category: discover ? ModuleCategory.music : ModuleCategory.movies,
      );

  final servers = <String, FakeServer>{};

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final server = servers.putIfAbsent(context.instance.name, FakeServer.new);
    final Capability? found = switch (T) {
      const (WantedProvider) => switch (server) {
        FakeServer(controlled: false) => _Wanted(server),
        FakeServer(defaultOrder: null) => _ControlledWanted(server),
        _ => _OrderedWanted(server),
      },
      const (CommandProvider) => _Commands(server),
      _ => null,
    };
    return found as T?;
  }
}

class _FixedLayout extends WantedLayoutController {
  _FixedLayout(this.layout);

  final WantedLayout layout;

  @override
  WantedLayout build() => layout;
}

class WantedHarness {
  WantedHarness._(this.app, this._module, this.ids);

  final TestApp app;
  final _WantedModule _module;

  final Map<String, String> ids;

  FakeServer server(String name) =>
      _module.servers.putIfAbsent(name, FakeServer.new);

  static Future<WantedHarness> start(
    WidgetTester tester, {
    List<String> names = const ['Films', 'Shows'],
    bool commands = true,
    bool discover = false,
    Size size = const Size(400, 800),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final module = _WantedModule(commands: commands, discover: discover);
    final app = await TestApp.start(tester, modules: [module]);
    final ids = {for (final name in names) name: await app.add(module, name)};
    return WantedHarness._(app, module, ids);
  }

  Future<void> removed(String name, MediaKind kind, int id) =>
      app.services.cache.scope(ids[name]!).remove(kind, id);

  Movie movie(
    String name,
    int id, {
    String? title,
    ItemState state = ItemState.missing,
    DateTime? lastSearchTime,
    bool monitored = true,
    DateTime? inCinemas,
    DateTime? digitalRelease,
    DateTime? physicalRelease,
    List<MediaImage> images = const [],
    String? cutoff,
    String? quality,
  }) => Movie(
    ref: ItemRef(instanceId: ids[name]!, kind: MediaKind.movie, remoteId: id),
    title: title ?? 'Film $id',
    sortTitle: title ?? 'film $id',
    year: 2020,
    monitored: monitored,
    state: state,
    qualityCutoff: cutoff,
    fileQuality: quality,
    lastSearchTime: lastSearchTime,
    inCinemas: inCinemas,
    digitalRelease: digitalRelease,
    physicalRelease: physicalRelease,
    images: images,
  );

  Album album(
    String name,
    int id, {
    String? title,
    String? artist,
    ItemState state = ItemState.missing,
    DateTime? lastSearchTime,
    DateTime? releaseDate,
    bool monitored = true,
  }) => Album(
    ref: ItemRef(instanceId: ids[name]!, kind: MediaKind.album, remoteId: id),
    title: title ?? 'Album $id',
    sortTitle: title ?? 'album $id',
    parent: ItemRef(
      instanceId: ids[name]!,
      kind: MediaKind.artist,
      remoteId: 9,
    ),
    parentTitle: artist ?? 'Some Artist',
    monitored: monitored,
    state: state,
    year: releaseDate?.year,
    releaseDate: releaseDate,
    lastSearchTime: lastSearchTime,
  );

  Book book(
    String name,
    int id, {
    String? title,
    String? author,
    ItemState state = ItemState.missing,
    DateTime? lastSearchTime,
    DateTime? releaseDate,
    bool monitored = true,
  }) => Book(
    ref: ItemRef(instanceId: ids[name]!, kind: MediaKind.book, remoteId: id),
    title: title ?? 'Book $id',
    sortTitle: title ?? 'book $id',
    parent: ItemRef(
      instanceId: ids[name]!,
      kind: MediaKind.author,
      remoteId: 9,
    ),
    parentTitle: author ?? 'Some Author',
    monitored: monitored,
    state: state,
    year: releaseDate?.year,
    releaseDate: releaseDate,
    lastSearchTime: lastSearchTime,
  );

  Episode episode(
    String name,
    int id, {
    String title = 'Pilot',
    SeriesType seriesType = SeriesType.standard,
    int? absolute,
    DateTime? airDay,
    String? series,
    DateTime? lastSearchTime,
    String? cutoff,
    ItemState state = ItemState.missing,
    String? quality,
    bool monitored = true,
  }) => Episode(
    ref: ItemRef(instanceId: ids[name]!, kind: MediaKind.episode, remoteId: id),
    title: title,
    sortTitle: '$id',
    parentTitle: series ?? 'The Show',
    parent: ItemRef(
      instanceId: ids[name]!,
      kind: MediaKind.series,
      remoteId: 9,
    ),
    monitored: monitored,
    state: state,
    seasonNumber: 1,
    episodeNumber: id,
    airDateUtc: DateTime.utc(DateTime.now().year - 1, 3, 4, 12),
    seriesType: seriesType,
    absoluteEpisodeNumber: absolute,
    airDay: airDay,
    lastSearchTime: lastSearchTime,
    qualityCutoff: cutoff,
    hasFile: quality != null,
    file: quality == null
        ? null
        : MediaFile(
            id: id,
            path: '/tv/$id.mkv',
            size: 1,
            quality: Quality(id: 1, name: quality),
          ),
  );

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    bool settle = true,
    bool trueBlack = false,
    DisplayPreferences display = const DisplayPreferences(),
    WantedLayout layout = WantedLayout.list,
    Locale? locale,
    TextDirection? direction,
    List<Override> overrides = const [],
  }) async {
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (context, state) => const WantedScreen()),
        GoRoute(
          path: '/service/:instanceId/discover',
          builder: (context, state) => Scaffold(
            body: Text('discover ${state.pathParameters['instanceId']}'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(app.services),
          wantedLayoutProvider.overrideWith(() => _FixedLayout(layout)),
          ...overrides,
        ],
        retry: (_, _) => null,
        child: MaterialApp.router(
          locale: locale,
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => Directionality(
            textDirection: direction ?? Directionality.of(context),
            child: DisplayFormatsScope(
              preferences: display,
              child: MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
            ),
          ),
          routerConfig: router,
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await step(tester);
    }
  }

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}

Future<void> openOptions(WidgetTester tester) async {
  await tester.tap(find.byTooltip('More options'));
  await tester.pumpAndSettle();
}

Future<void> startSelecting(WidgetTester tester) async {
  await openOptions(tester);
  await tester.tap(find.text('Select'));
  await tester.pumpAndSettle();
}

Future<void> expectInOptions(
  WidgetTester tester,
  Finder finder,
  Matcher matcher,
) async {
  await openOptions(tester);
  expect(finder, matcher);
  await closeOptions(tester);
}

Future<void> closeOptions(WidgetTester tester) async {
  await tester.tapAt(const Offset(1, 1));
  await tester.pumpAndSettle();
}

Future<void> step(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}
