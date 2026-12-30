library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/platform/home_widget.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/home/home_section.dart';
import 'package:arr_client/features/home/tonight_feed.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart';
import '../activity/queue/support.dart' show FakeQueue, step;

Future<void> pumpHomeOf(WidgetTester tester, TestApp app, DateTime now) async {
  final router = createRouter(app.services.modules);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appServicesProvider.overrideWithValue(app.services),
        clockProvider.overrideWithValue(() => now),
      ],
      retry: (_, _) => null,
      child: MaterialApp.router(
        theme: ArrTheme.light(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await settle(tester);
  await tester.pumpAndSettle();
  await tester.pump(const Duration(seconds: 10));
}

Finder inBlocks(Finder finder) =>
    find.descendant(of: find.byType(HomeSection), matching: finder);

Finder inRail(String heading, Finder finder) => find.descendant(
  of: find
      .ancestor(of: find.text(heading), matching: find.byType(PosterRail))
      .first,
  matching: finder,
);

Finder railCard(String heading, String title) => inRail(
  heading,
  find.byWidgetPredicate(
    (widget) => widget is PosterCard && widget.title == title,
  ),
);

Finder serviceDetailsHeader() => find.byKey(const ValueKey('service-details'));

Future<void> openServiceDetails(WidgetTester tester) async {
  final header = serviceDetailsHeader();
  await tester.scrollUntilVisible(
    header,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(header);
  await tester.pump();
  await tester.tap(header);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Finder serviceMoreChip() => find.byKey(const ValueKey(('chip', 'more')));

Future<void> openServiceMore(WidgetTester tester) async {
  final chip = serviceMoreChip();
  await tester.scrollUntilVisible(
    chip,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(chip);
  await tester.pump();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

Finder pageCards() => find.byElementPredicate(
  (element) =>
      element.widget is PosterCard &&
      element.findAncestorWidgetOfExactType<TonightFeed>() == null,
  skipOffstage: false,
);

class ArtworkSpy {
  ArtworkSpy({this.serve});

  final ImageProvider<Object>? Function(MediaImage image)? serve;
  final asked = <Uri>[];
  final served = <Uri>[];
  final askedPaths = <String>[];

  Override get override => scopeProvider.overrideWith(() => _SpyScope(this));
}

class _SpyLoader implements ArtworkLoader {
  _SpyLoader(this.spy, this.inner);

  final ArtworkSpy spy;
  final ArtworkLoader inner;

  @override
  ImageProvider<Object>? image(MediaImage image) {
    final url = image.remoteUrl;
    if (url != null) spy.asked.add(url);
    if (image.instancePath case final path?) spy.askedPaths.add(path);
    final serve = spy.serve;
    final provider = serve == null ? inner.image(image) : serve(image);
    if (url != null && provider != null) spy.served.add(url);
    return provider;
  }
}

class _SpyScope extends ScopeNotifier {
  _SpyScope(this.spy);

  final ArtworkSpy spy;

  @override
  ProfileScope? build() {
    final services = ref.watch(appServicesProvider);
    final changes = services.registry.changes.listen(
      (scope) => state = _spied(scope, services.log),
    );
    ref.onDispose(changes.cancel);
    return _spied(services.registry.scope, services.log);
  }

  ProfileScope? _spied(ProfileScope? scope, Logger log) => scope == null
      ? null
      : ProfileScope(
          profileId: scope.profileId,
          isCurrent: () => scope.isCurrent,
          log: log,
          instances: [
            for (final active in scope.instances)
              ActiveInstance(
                module: active.module,
                isCurrent: () => active.isCurrent,
                connection: active.connection,
                context: InstanceContext(
                  instance: active.context.instance,
                  http: active.context.http,
                  artwork: _SpyLoader(spy, active.context.artwork),
                  navigator: active.context.navigator,
                  cache: active.context.cache,
                  logger: active.context.logger,
                  session: active.context.session,
                  seen: active.context.seen,
                  episodeColumns: active.context.episodeColumns,
                  discoverLayout: active.context.discoverLayout,
                  files: active.context.files,
                  watchRegion: active.context.watchRegion,
                ),
              ),
          ],
        );
}

class FakeServer {
  final releases = <CalendarEvent>[];
  final imports = <ImportedItem>[];
  var issues = <HealthIssue>[];
  var disks = <DiskSpace>[];
  var reportsDisks = true;
  var systemReports = false;
  final queue = FakeQueue();
  FakeLibrary library = FakeLibrary(items: <LibraryItem>[]);

  ServiceFailure? failure;

  ServiceFailure? eventsFailure;

  ServiceFailure? recentFailure;

  Completer<void>? held;

  var importReads = 0;
  var recentReads = 0;
  ImportCoverage? importCoverage;
  ServiceFailure? importInterruption;
  var eventReads = 0;
  var healthReads = 0;

  var missing = <LibraryItem>[];
  int? missingTotal;
  var missingReads = 0;
  ServiceFailure? missingFailure;
  Completer<void>? missingHeld;
  final searches = <List<int>>[];
  Completer<void>? searching;
  Result<Command, ServiceFailure>? searchAnswer;

  Future<Result<List<T>, ServiceFailure>> answer<T>(List<T> value) async {
    await held?.future;
    final failure = this.failure;
    return failure == null ? Ok(value) : Err(failure);
  }
}

class CollectionsLibrary extends FakeLibrary implements MovieCollectionsEntry {
  CollectionsLibrary(this.instanceId) : super(items: <LibraryItem>[]);

  final String instanceId;

  @override
  ModuleRoute get collectionsRoute =>
      ModuleRoute(instanceId: instanceId, path: 'radarr/collections');
}

class UnmappedLibrary extends FakeLibrary implements UnmappedFilesEntry {
  UnmappedLibrary(this.instanceId) : super(items: <LibraryItem>[]);

  final String instanceId;

  @override
  ModuleRoute get unmappedFilesRoute =>
      ModuleRoute(instanceId: instanceId, path: 'readarr/unmapped');
}

class _Calendar implements CalendarProvider {
  _Calendar(this.server);

  final FakeServer server;

  @override
  ServiceResult<List<CalendarEvent>> events(
    DateTime from,
    DateTime to, {
    bool unmonitored = false,
  }) {
    server.eventReads++;
    final failure = server.eventsFailure;
    if (failure != null) return Future.value(Err(failure));
    return server.answer([
      for (final event in server.releases)
        if (!event.date.isBefore(from) &&
            event.date.isBefore(to) &&
            (unmonitored || event.slot?.monitored != false) &&
            (unmonitored || event.state != ItemState.unmonitored))
          event,
    ]);
  }

  @override
  ServiceResult<List<ImportedItem>> importedOn(DateTime day) {
    server.importReads++;
    return server.answer([
      for (final item in server.imports)
        if (dayOf(item.importedAt) == day) item,
    ]);
  }

  @override
  ServiceResult<List<ImportedItem>> recentlyAdded() {
    server.recentReads++;
    final failure = server.recentFailure;
    if (failure != null) return Future.value(Err(failure));
    final coverage = server.importCoverage;
    return server.answer<ImportedItem>(
      coverage == null
          ? List.of(server.imports)
          : RecentImports(
              server.imports,
              coverage: coverage,
              interruption: server.importInterruption,
            ),
    );
  }
}

class _Health implements HealthProvider {
  _Health(this.server);

  final FakeServer server;

  @override
  bool get providesDiskSpace => server.reportsDisks;

  @override
  ServiceResult<List<HealthIssue>> health() {
    server.healthReads++;
    return server.answer(server.issues);
  }

  @override
  ServiceResult<List<DiskSpace>> diskSpace() => server.answer(server.disks);
}

class _Reports extends _Health implements SystemReports {
  _Reports(super.server);

  static const _down = ServerError(statusCode: 500);

  @override
  bool get providesRootFolders => true;

  @override
  bool get providesTasks => true;

  @override
  bool get providesUpdates => true;

  @override
  ServiceResult<SystemStatus> systemStatus() async => const Err(_down);

  @override
  ServiceResult<List<RootFolder>> rootFolders() async => const Err(_down);

  @override
  ServiceResult<List<ServerTask>> tasks() async => const Err(_down);

  @override
  ServiceResult<List<ScheduledTask>> scheduledTasks() async => const Err(_down);

  @override
  ServiceResult<List<ServerUpdate>> updates() async => const Err(_down);

  @override
  ServiceResult<ServerLogPage> events({
    ServerLogLevel? atLeast,
    int page = 1,
    int pageSize = 50,
  }) async => const Err(_down);
}

class _Wanted implements WantedProvider {
  _Wanted(this.server);

  final FakeServer server;

  @override
  ServiceResult<ResultPage<LibraryItem>> missing({int page = 1}) async {
    server.missingReads++;
    await server.missingHeld?.future;
    final failure = server.missingFailure;
    if (failure != null) return Err(failure);
    return Ok(
      ResultPage(
        items: server.missing,
        page: page,
        hasMore: false,
        total: server.missingTotal,
      ),
    );
  }

  @override
  ServiceResult<ResultPage<LibraryItem>> cutoffUnmet({int page = 1}) async =>
      Ok(ResultPage(items: const [], page: page, hasMore: false));
}

class _Commands implements CommandProvider {
  _Commands(this.server);

  final FakeServer server;

  @override
  bool supports(CommandAction action, MediaTarget target) => true;

  @override
  ServiceResult<Command> search(List<MediaTarget> targets) async {
    server.searches.add([for (final target in targets) target.item.remoteId]);
    await server.searching?.future;
    return server.searchAnswer ??
        const Ok(Command(id: 1, name: 'Search', status: CommandStatus.queued));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _HomeModule extends FakeModule {
  _HomeModule(
    Set<CapabilityKind> offers,
    ModuleCategory category,
    this.commands,
  ) : super('home', offers: offers, category: category);

  final CommandProvider? commands;

  final servers = <String, FakeServer>{};

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final server = servers.putIfAbsent(context.instance.name, FakeServer.new);
    final Capability? found = switch (T) {
      const (CalendarProvider) => _Calendar(server),
      const (HealthProvider) =>
        server.systemReports ? _Reports(server) : _Health(server),
      const (QueueProvider) => server.queue,
      const (LibraryProvider) => server.library,
      const (WantedProvider) => _Wanted(server),
      const (CommandProvider) => commands ?? _Commands(server),
      _ => null,
    };
    return found as T?;
  }
}

class HomeHarness {
  HomeHarness._(this.app, this._module, this.ids, this.now, this.itemKind);

  final TestApp app;
  final _HomeModule _module;

  final Map<String, String> ids;

  DateTime now;

  final MediaKind itemKind;

  FakeServer server(String name) =>
      _module.servers.putIfAbsent(name, FakeServer.new);

  static Future<HomeHarness> start(
    WidgetTester tester, {
    required DateTime now,
    List<String> names = const ['Films', 'Shows'],
    Size size = const Size(400, 4000),
    ModuleCategory category = ModuleCategory.movies,
    MediaKind itemKind = MediaKind.movie,
    CommandProvider? commands,
    List<FakeModule> extra = const [],
    HomeWidget homeWidget = const NoHomeWidget(),
    Set<CapabilityKind> offers = const {
      CapabilityKind.calendar,
      CapabilityKind.health,
      CapabilityKind.queue,
    },
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final module = _HomeModule(offers, category, commands);
    final app = await TestApp.start(
      tester,
      modules: [module, ...extra],
      homeWidget: homeWidget,
    );
    final ids = {for (final name in names) name: await app.add(module, name)};
    return HomeHarness._(app, module, ids, now, itemKind);
  }

  ItemRef _ref(String name, int id) =>
      ItemRef(instanceId: ids[name]!, kind: itemKind, remoteId: id);

  void release(String name, String title, DateTime date, {int id = 1}) =>
      server(name).releases.add(
        CalendarEvent(
          itemRef: _ref(name, id),
          title: title,
          date: date,
          dateKind: CalendarDateKind.digitalRelease,
          state: ItemState.missing,
        ),
      );

  void premiere(
    String name,
    String title,
    DateTime date, {
    int id = 1,
    CalendarDateKind kind = CalendarDateKind.digitalRelease,
    ItemState state = ItemState.missing,
    List<MediaImage> images = const [],
  }) => server(name).releases.add(
    CalendarEvent(
      images: images,
      itemRef: _ref(name, id),
      title: title,
      date: date,
      dateKind: kind,
      state: state,
    ),
  );

  void artist(
    String name,
    String title, {
    int id = 1,
    ItemState state = ItemState.missing,
    bool monitored = true,
    int albums = 0,
    int files = 0,
    int tracks = 0,
    int size = 0,
  }) => server(name).library.items.add(
    Artist(
      ref: ItemRef(
        instanceId: ids[name]!,
        kind: MediaKind.artist,
        remoteId: id,
      ),
      title: title,
      sortTitle: title,
      monitored: monitored,
      state: state,
      albumCount: albums,
      trackFileCount: files,
      trackCount: tracks,
      sizeOnDisk: size,
    ),
  );

  void author(
    String name,
    String title, {
    int id = 1,
    ItemState state = ItemState.missing,
    bool monitored = true,
    int books = 0,
    int onDisk = 0,
    int wanted = 0,
    int size = 0,
  }) => server(name).library.items.add(
    Author(
      ref: ItemRef(
        instanceId: ids[name]!,
        kind: MediaKind.author,
        remoteId: id,
      ),
      title: title,
      sortTitle: title,
      monitored: monitored,
      state: state,
      totalBookCount: books,
      availableBookCount: onDisk,
      bookCount: wanted,
      sizeOnDisk: size,
    ),
  );

  void movie(
    String name,
    String title, {
    int id = 1,
    ItemState state = ItemState.missing,
    bool monitored = true,
    bool hasFile = false,
    int size = 0,
  }) => server(name).library.items.add(
    Movie(
      ref: _ref(name, id),
      title: title,
      sortTitle: title,
      monitored: monitored,
      state: state,
      hasFile: hasFile,
      sizeOnDisk: size,
    ),
  );

  void airing(
    String name,
    String title,
    DateTime at, {
    int id = 1,
    Duration runtime = const Duration(minutes: 30),
    ItemState state = ItemState.missing,
    bool monitored = true,
  }) => server(name).releases.add(
    CalendarEvent(
      itemRef: ItemRef(
        instanceId: ids[name]!,
        kind: MediaKind.episode,
        remoteId: id,
      ),
      title: title,
      date: at.toUtc(),
      dateKind: CalendarDateKind.airDate,
      state: state,
      slot: EpisodeSlot(
        hasFile: state == ItemState.downloaded,
        downloading: state == ItemState.downloading,
        monitored: monitored,
        runtime: runtime,
      ),
    ),
  );

  void imported(
    String name,
    String title,
    DateTime at, {
    int id = 1,
    List<MediaImage> images = const [],
  }) => server(name).imports.add(
    ImportedItem(
      images: images,
      title: title,
      importedAt: at.toUtc(),
      itemRef: _ref(name, id),
      quality: const Quality(id: 7, name: 'WEBDL-1080p'),
    ),
  );

  Future<void> pump(
    WidgetTester tester, {
    double? textScale,
    bool trueBlack = false,
    bool rtl = false,
    DisplayPreferences display = const DisplayPreferences(),
    DateTime Function()? clock,
    List<Override> overrides = const [],
  }) async {
    final router = createRouter(app.services.modules);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(app.services),
          clockProvider.overrideWithValue(clock ?? () => now),
          ...overrides,
        ],
        retry: (_, _) => null,
        child: MaterialApp.router(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: DisplayFormatsScope(
              preferences: display,
              child: MediaQuery(
                data: textScale == null
                    ? MediaQuery.of(context)
                    : MediaQuery.of(context)
                          .copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
            ),
          ),
          routerConfig: router,
        ),
      ),
    );
    await settle(tester);
    await step(tester);
  }

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}
