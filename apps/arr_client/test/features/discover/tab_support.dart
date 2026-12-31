library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:drift/drift.dart' show QueryExecutor;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart';

typedef TabPage = Result<ResultPage<DiscoveryTitle>, ServiceFailure>;

TabPage tabPage(List<DiscoveryTitle> titles) =>
    Ok(ResultPage(items: titles, page: 1, hasMore: false));

DiscoveryTitle entry(
  int tmdbId,
  String name, {
  DiscoveryMediaType type = DiscoveryMediaType.movie,
  int? year = 2024,
  DateTime? releaseDate,
  Availability availability = Availability.unknown,
  RequestStatus? requestStatus,
  String? poster,
  String? backdrop,
  bool hasActiveRequest = false,
  double? rating,
  String? overview,
}) => DiscoveryTitle(
  tmdbId: tmdbId,
  mediaType: type,
  title: name,
  year: year,
  releaseDate: releaseDate,
  availability: availability,
  availability4k: Availability.unknown,
  requestStatus: requestStatus,
  hasActiveRequest: hasActiveRequest,
  rating: rating,
  overview: overview,
  backdrop: backdrop == null
      ? null
      : MediaImage(
          type: MediaImageType.fanart,
          remoteUrl: Uri.parse('https://images.invalid/$backdrop.jpg'),
        ),
  poster: poster == null
      ? null
      : MediaImage(
          type: MediaImageType.poster,
          remoteUrl: Uri.parse('https://images.invalid/$poster.jpg'),
        ),
);

MediaRequest askedFor(
  int id, {
  int? tmdb,
  DiscoveryMediaType type = DiscoveryMediaType.movie,
  RequestStatus status = RequestStatus.pending,
  Availability availability = Availability.unknown,
  DateTime? created,
  int by = 1,
}) => MediaRequest(
  id: id,
  titleRef: DiscoveryRef(mediaType: type, tmdbId: tmdb ?? 1000 + id),
  requestedBy: ServiceUser(id: by, name: 'Me'),
  status: status,
  availability: availability,
  is4k: false,
  createdAt: created,
);

class _DetailsByTmdb {
  _DetailsByTmdb(this._known);

  final Map<DiscoveryRef, DiscoveryTitle> _known;

  void operator []=(int tmdbId, DiscoveryTitle title) {
    for (final type in DiscoveryMediaType.values) {
      _known[DiscoveryRef(mediaType: type, tmdbId: tmdbId)] = title;
    }
  }
}

class TabSeerr
    implements
        DiscoveryProvider,
        RankedDiscovery,
        RequestProvider,
        RequestOverview,
        PersonCreditsRead {
  String instanceId = '';
  var routeFails = false;
  var ranks = false;
  final rankedPages = <(DiscoveryMediaType, DiscoveryOrder), TabPage>{};
  final rankedAsks = <(DiscoveryMediaType, DiscoveryOrder, DateTime)>[];
  final browsed = <int, TabPage>{};
  final browseAsks = <int>[];

  final credits = <int, List<DiscoveryTitle>>{};
  final creditFailing = <int>{};
  final creditThrowing = <int>{};
  final creditAsks = <int>[];

  @override
  ServiceResult<List<DiscoveryTitle>> creditsOf(int personId) async {
    creditAsks.add(personId);
    await gate?.future;
    if (creditThrowing.contains(personId)) throw StateError('broke');
    if (creditFailing.contains(personId)) return const Err(Unreachable());
    return Ok(credits[personId] ?? const []);
  }

  @override
  bool get ranksTitles => ranks;

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> ranked(
    DiscoveryMediaType mediaType,
    DiscoveryOrder order, {
    required DateTime today,
    int page = 1,
  }) async {
    rankedAsks.add((mediaType, order, today));
    await gate?.future;
    return rankedPages[(mediaType, order)] ?? tabPage(const []);
  }

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> browse(
    DiscoveryMediaType mediaType,
    DiscoveryFacet facet, {
    int page = 1,
  }) async {
    browseAsks.add(facet.id);
    await gate?.future;
    return browsed[facet.id] ?? tabPage(const []);
  }

  final pages = <DiscoveryCategory, TabPage>{};
  final asked = <DiscoveryCategory>[];
  final related_ = <int, TabPage>{};
  final relatedAsks = <int>[];
  final searches = <String, TabPage>{};
  final genreAnswers =
      <DiscoveryMediaType, Result<List<DiscoveryFacet>, ServiceFailure>>{};
  final genreAsks = <DiscoveryMediaType>[];
  Completer<void>? gate;
  RequestBoard waiting = const RequestBoard(
    counts: RequestCounts(
      pending: 0,
      processing: 0,
      available: 0,
      declined: 0,
      failed: 0,
    ),
    scope: RequestScope.everyone,
  );

  SessionUser sessionUser = const SessionUser(
    id: 1,
    name: 'Me',
    permissions: {
      ServicePermission.requestMovies,
      ServicePermission.requestSeries,
      ServicePermission.autoApproveMovies,
      ServicePermission.autoApproveSeries,
    },
  );
  ServiceFailure? sessionFailure;
  Completer<void>? sessionGate;
  var sessionReads = 0;

  @override
  ServiceResult<SessionUser> session() async {
    sessionReads++;
    await sessionGate?.future;
    final failure = sessionFailure;
    return failure == null ? Ok(sessionUser) : Err(failure);
  }

  ServiceFailure? requestFailure;
  final requestsMade = <int>[];

  @override
  ServiceResult<MediaRequest> request(
    DiscoveryTitle title, {
    required bool is4k,
    List<int> seasons = const [],
  }) async {
    requestsMade.add(title.tmdbId);
    return Err(requestFailure ?? const Forbidden());
  }

  @override
  ModuleRoute requestRoute(DiscoveryTitle title, {required bool is4k}) {
    if (routeFails) throw StateError('no route');
    return ModuleRoute(
      instanceId: instanceId,
      path: 'seerr/items/request-${title.tmdbId}',
    );
  }

  int count(DiscoveryCategory category) =>
      asked.where((ask) => ask == category).length;

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> discover(
    DiscoveryCategory category, {
    int page = 1,
  }) async {
    asked.add(category);
    await gate?.future;
    return pages[category] ?? tabPage(const []);
  }

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> related(
    DiscoveryRef ref, {
    int page = 1,
  }) async {
    relatedAsks.add(ref.tmdbId);
    await gate?.future;
    return related_[ref.tmdbId] ?? tabPage(const []);
  }

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> search(
    String term, {
    int page = 1,
  }) async => searches[term] ?? tabPage(const []);

  late final details = _DetailsByTmdb(knownTitles);
  ServiceFailure? detailFailure;

  @override
  ServiceResult<List<DiscoveryFacet>> genres(
    DiscoveryMediaType mediaType,
  ) async {
    genreAsks.add(mediaType);
    return genreAnswers[mediaType] ?? const Ok([]);
  }

  List<MediaRequest> everyRequest = const [];
  ServiceFailure? listFailure;
  var listThrows = false;
  final listAsks = <bool>[];
  var holdLists = false;
  final heldLists =
      <Completer<Result<ResultPage<MediaRequest>, ServiceFailure>>>[];
  Completer<void>? listGate;

  @override
  ServiceResult<ResultPage<MediaRequest>> list({
    int page = 1,
    bool pendingOnly = false,
    bool ownOnly = false,
    bool failedOnly = false,
  }) async {
    listAsks.add(ownOnly);
    if (holdLists) {
      final held =
          Completer<Result<ResultPage<MediaRequest>, ServiceFailure>>();
      heldLists.add(held);
      return held.future;
    }
    await listGate?.future;
    if (listThrows) throw StateError('the list broke');
    final failure = listFailure;
    if (failure != null) return Err(failure);
    return Ok(
      ResultPage(
        items: [
          for (final request in everyRequest)
            if (!ownOnly || request.requestedBy.id == sessionUser.id) request,
        ],
        page: 1,
        hasMore: false,
      ),
    );
  }

  final knownTitles = <DiscoveryRef, DiscoveryTitle>{};
  final detailAsks = <DiscoveryRef>[];
  final detailFails = <DiscoveryRef>{};
  final detailThrows = <DiscoveryRef>{};
  Completer<void>? detailGate;
  var detailActive = 0;
  var detailPeak = 0;

  @override
  ServiceResult<DiscoveryTitle> detail(DiscoveryRef ref) async {
    detailAsks.add(ref);
    detailActive++;
    if (detailActive > detailPeak) detailPeak = detailActive;
    try {
      await detailGate?.future;
      if (detailFailure case final failure?) return Err(failure);
      if (detailThrows.contains(ref)) throw StateError('the lookup broke');
      final known = knownTitles[ref];
      if (detailFails.contains(ref) || known == null) {
        return const Err(Unreachable());
      }
      return Ok(known);
    } finally {
      detailActive--;
    }
  }

  @override
  ServiceResult<RequestBoard> board() async =>
      boardFails ? const Err(Unreachable()) : Ok(waiting);

  bool boardFails = false;

  @override
  Stream<RequestSend> get sends => const Stream.empty();

  @override
  ModuleRoute entryRoute() =>
      ModuleRoute(instanceId: instanceId, path: 'seerr/items/discover');

  @override
  ModuleRoute categoryRoute(DiscoveryCategory category) => ModuleRoute(
    instanceId: instanceId,
    path: 'seerr/items/category-${category.name}',
  );

  @override
  ModuleRoute facetRoute(
    DiscoveryMediaType mediaType,
    DiscoveryFacet facet,
  ) => ModuleRoute(
    instanceId: instanceId,
    path: 'seerr/items/facet-${mediaType.name}-${facet.kind.name}-${facet.id}',
  );

  @override
  ModuleRoute detailRoute(DiscoveryTitle title) {
    if (routeFails) throw StateError('no route');
    return ModuleRoute(
      instanceId: instanceId,
      path: 'seerr/items/title-${title.tmdbId}',
    );
  }

  @override
  ModuleRoute requestsRoute({
    RequestStateFilter? state,
    RequestScope? scope,
    int? counted,
  }) => ModuleRoute(
    instanceId: instanceId,
    path:
        'seerr/items/requests-${state?.name}-$counted'
        '${scope == null ? '' : '-${scope.name}'}',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SeerrModule extends FakeModule {
  _SeerrModule(this.seerr, Set<ServicePermission> permissions)
    : super(
        'seerr',
        offers: const {CapabilityKind.discovery, CapabilityKind.request},
        category: ModuleCategory.requests,
        permissions: permissions,
      );

  final TabSeerr seerr;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    seerr.instanceId = context.instance.id;
    final Capability? found = switch (T) {
      const (DiscoveryProvider) => seerr,
      const (RequestProvider) => seerr,
      _ => null,
    };
    return found as T?;
  }
}

typedef TabLibrary = ({
  String name,
  ModuleCategory category,
  FakeLibrary library,
});

class TabHarness {
  TabHarness._(
    this.app,
    this.seerr,
    this.router,
    this.instanceId,
    this.libraryIds,
    this._semantics,
  );

  final Map<String, String> libraryIds;

  final SemanticsHandle _semantics;
  final TestApp app;
  final TabSeerr seerr;
  final GoRouter router;
  final String instanceId;

  static const browsing = {
    ServicePermission.requestMovies,
    ServicePermission.requestSeries,
  };

  static const managing = {
    ServicePermission.requestMovies,
    ServicePermission.requestSeries,
    ServicePermission.manageRequests,
  };

  static Future<TabHarness> start(
    WidgetTester tester, {
    Set<ServicePermission> permissions = browsing,
    Size size = const Size(400, 3200),
    void Function(TabSeerr seerr)? seed,
    List<TabLibrary> libraries = const [],
    List<FakeModule> extra = const [],
    QueryExecutor? database,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final seerr = TabSeerr();
    seed?.call(seerr);
    final module = _SeerrModule(seerr, permissions);
    final held = [
      for (final entry in libraries)
        (
          entry,
          FakeModule(
            entry.name.toLowerCase(),
            offers: const {CapabilityKind.library},
            category: entry.category,
            itemKind: entry.category == ModuleCategory.movies
                ? MediaKind.movie
                : MediaKind.series,
            library: (_) => entry.library,
          ),
        ),
    ];
    final app = await TestApp.start(
      tester,
      modules: [module, for (final (_, held) in held) held, ...extra],
      database: database,
    );
    final id = await app.add(module, 'Seerr');
    final libraryIds = {
      for (final (entry, held) in held)
        entry.name: await app.add(held, entry.name),
    };
    final router = createRouter(app.services.modules);
    addTearDown(router.dispose);
    return TabHarness._(app, seerr, router, id, libraryIds, semantics);
  }

  Future<void> pump(
    WidgetTester tester, {
    double? textScale,
    bool trueBlack = false,
    DateTime? now,
    DateTime Function()? clock,
    List<Override> overrides = const [],
    String at = '/discover',
    bool rtl = false,
  }) async {
    router.go(at);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(app.services),
          if (clock != null)
            clockProvider.overrideWithValue(clock)
          else if (now != null)
            clockProvider.overrideWithValue(() => now),
          ...overrides,
        ],
        retry: (_, _) => null,
        child: MaterialApp.router(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          themeMode: ThemeMode.system,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: textScale == null
                ? MediaQuery.of(context)
                : MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(textScale)),
            child: rtl
                ? Directionality(
                    textDirection: TextDirection.rtl,
                    child: child!,
                  )
                : child!,
          ),
          routerConfig: router,
        ),
      ),
    );
    await settle(tester);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> stop(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 20));
    _semantics.dispose();
    await app.stop(tester);
  }
}
