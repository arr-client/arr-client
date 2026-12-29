library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/discover/discover_data.dart';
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

typedef Page = Result<ResultPage<DiscoveryTitle>, ServiceFailure>;

DiscoveryTitle title(
  int tmdbId, {
  String? name,
  int? tvdbId,
  int? year = 2024,
  MediaImage? poster,
  DiscoveryMediaType type = DiscoveryMediaType.series,
  Availability availability = Availability.unknown,
}) => DiscoveryTitle(
  tmdbId: tmdbId,
  mediaType: type,
  title: name ?? 'Show $tmdbId',
  tvdbId: tvdbId,
  year: year,
  poster: poster,
  availability: availability,
  availability4k: Availability.unknown,
);

Finder cardTitle(String name) => find.descendant(
  of: find.byType(PosterCard),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Text &&
        widget.data == name &&
        (widget.maxLines ?? 0) > 0 &&
        widget.maxLines! < 4,
  ),
);

Page pageOf(List<DiscoveryTitle> titles) =>
    Ok(ResultPage(items: titles, page: 1, hasMore: false));

class FakeSeerr implements DiscoveryProvider {
  String instanceId = '';
  final pages = <DiscoveryCategory, Page>{};
  final related_ = <int, Page>{};
  final similars = <int, Page>{};
  Error? similarThrows;
  final similarRefs = <DiscoveryRef>[];
  final asked = <String>[];
  Completer<void>? gate;

  int count(String name) => asked.where((ask) => ask == name).length;

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> discover(
    DiscoveryCategory category, {
    int page = 1,
  }) async {
    asked.add(category.name);
    await gate?.future;
    return pages[category] ?? pageOf(const []);
  }

  final searches = <String, Page>{};
  Result<List<DiscoveryFacet>, ServiceFailure> genreAnswer = const Ok([]);
  final browsed = <String, Page>{};

  @override
  ServiceResult<List<DiscoveryFacet>> genres(
    DiscoveryMediaType mediaType,
  ) async {
    asked.add('genres ${mediaType.name}');
    return genreAnswer;
  }

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> browse(
    DiscoveryMediaType mediaType,
    DiscoveryFacet facet, {
    int page = 1,
  }) async {
    asked.add('browse ${facet.kind.name} ${facet.id}');
    await gate?.future;
    return browsed['${facet.kind.name} ${facet.id}'] ?? pageOf(const []);
  }

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> search(
    String term, {
    int page = 1,
  }) async {
    asked.add('search $term');
    return searches[term] ?? pageOf(const []);
  }

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> related(
    DiscoveryRef ref, {
    int page = 1,
  }) async {
    asked.add('related ${ref.tmdbId}');
    return related_[ref.tmdbId] ?? pageOf(const []);
  }

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> similar(
    DiscoveryRef ref, {
    int page = 1,
  }) async {
    asked.add('similar ${ref.tmdbId}');
    similarRefs.add(ref);
    final answer = similars[ref.tmdbId] ?? pageOf(const []);
    await gate?.future;
    if (similarThrows case final error?) throw error;
    return answer;
  }

  @override
  ServiceResult<DiscoveryTitle> detail(DiscoveryRef ref) async {
    asked.add('detail ${ref.tmdbId}');
    return const Err(NotFound());
  }

  @override
  ModuleRoute entryRoute() =>
      ModuleRoute(instanceId: instanceId, path: 'seerr/items/discover');

  @override
  ModuleRoute detailRoute(DiscoveryTitle title) => ModuleRoute(
    instanceId: instanceId,
    path: 'seerr/items/title-${title.tmdbId}',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeRequests implements RequestProvider {
  String instanceId = '';

  @override
  ServiceResult<ResultPage<MediaRequest>> list({
    int page = 1,
    bool pendingOnly = false,
    bool ownOnly = false,
    bool failedOnly = false,
  }) async => const Ok(ResultPage(items: [], page: 1, hasMore: false));

  @override
  ModuleRoute requestRoute(DiscoveryTitle title, {required bool is4k}) =>
      ModuleRoute(
        instanceId: instanceId,
        path: 'seerr/items/request-${title.tmdbId}',
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeSonarrLookup implements LookupProvider, ImportLists {
  final terms = <String>[];
  var lists = <ImportList>[];
  ServiceFailure? listFailure;
  var listReads = 0;

  @override
  ServiceResult<List<ImportList>> importLists() async {
    listReads++;
    final failure = listFailure;
    return failure == null ? Ok(lists) : Err(failure);
  }

  final answers = <String, ServiceResult<List<AddCandidate>> Function()>{};
  var added = 0;

  @override
  Set<MediaKind> get itemKinds => kinds;

  Set<MediaKind> kinds = const {MediaKind.series};

  @override
  ServiceResult<List<AddCandidate>> lookup(String term) {
    terms.add(term);
    return answers[term]?.call() ?? Future.value(const Ok([]));
  }

  @override
  ServiceResult<AddOptions> addOptions(MediaKind kind) async =>
      const Err(Unreachable());

  @override
  ServiceResult<AddCandidate> find(AddCandidate candidate) async =>
      Ok(candidate);

  @override
  ServiceResult<ItemRef> add(AddCandidate candidate, AddChoices choices) {
    added++;
    throw StateError('A discovery screen must not add');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Module extends FakeModule {
  _Module(
    super.id, {
    required super.offers,
    super.category,
    super.itemKind,
    this.seerr,
    this.requests,
    this.lookup,
    this.fakeLibrary,
  });

  final FakeSeerr? seerr;
  final FakeRequests? requests;
  final FakeSonarrLookup? lookup;
  final FakeLibrary? fakeLibrary;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DiscoveryProvider) when seerr != null =>
        seerr!..instanceId = context.instance.id,
      const (RequestProvider) when requests != null =>
        requests!..instanceId = context.instance.id,
      const (LookupProvider) => lookup,
      const (LibraryProvider) => fakeLibrary,
      _ => null,
    };
    return found as T?;
  }
}

Series show(
  String instanceId,
  int id,
  String name, {
  int? tmdb,
  int? tvdb,
  DateTime? added,
  bool monitored = true,
  List<String> genres = const [],
}) => Series(
  genres: genres,
  ref: ItemRef(instanceId: instanceId, kind: MediaKind.series, remoteId: id),
  title: name,
  sortTitle: name.toLowerCase(),
  monitored: monitored,
  state: ItemState.downloaded,
  addedAt: added,
  ids: SeriesIds(tmdb: tmdb, tvdb: tvdb),
);

Movie film(
  String instanceId,
  int id,
  String name, {
  int? tmdb,
  int? year,
  DateTime? added,
  bool monitored = true,
  List<String> genres = const [],
}) => Movie(
  genres: genres,
  ref: ItemRef(instanceId: instanceId, kind: MediaKind.movie, remoteId: id),
  title: name,
  sortTitle: name.toLowerCase(),
  monitored: monitored,
  state: ItemState.downloaded,
  year: year,
  addedAt: added,
  ids: MovieIds(tmdb: tmdb),
);

class DiscoverHarness {
  DiscoverHarness._(
    this.app,
    this.sonarrId,
    this.seerrId,
    this.seerr,
    this.lookup,
    this.library,
    this.router,
  );

  final TestApp app;
  final String sonarrId;
  final String? seerrId;
  final FakeSeerr? seerr;
  final FakeSonarrLookup lookup;
  final FakeLibrary library;
  GoRouter router;

  static Future<DiscoverHarness> start(
    WidgetTester tester, {
    bool withSeerr = true,
    bool withRequests = true,
    Size size = const Size(400, 1400),
    List<Series> Function(String sonarrId)? shows,
    bool movies = false,
    List<Movie> Function(String radarrId)? films,
    FakeSonarrLookup? lookup,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    lookup ??= FakeSonarrLookup();
    final library = FakeLibrary(
      itemKind: movies ? MediaKind.movie : MediaKind.series,
    );
    lookup.kinds = {movies ? MediaKind.movie : MediaKind.series};
    final seerr = withSeerr ? FakeSeerr() : null;
    final sonarr = _Module(
      movies ? 'radarr' : 'sonarr',
      offers: {
        CapabilityKind.library,
        CapabilityKind.lookup,
        CapabilityKind.calendar,
      },
      category: movies ? ModuleCategory.movies : ModuleCategory.series,
      itemKind: movies ? MediaKind.movie : MediaKind.series,
      lookup: lookup,
      fakeLibrary: library,
    );
    final seerrModule = _Module(
      'seerr',
      offers: {
        CapabilityKind.discovery,
        if (withRequests) CapabilityKind.request,
      },
      category: ModuleCategory.requests,
      seerr: seerr,
      requests: withRequests ? FakeRequests() : null,
    );
    final app = await TestApp.start(
      tester,
      modules: [sonarr, if (withSeerr) seerrModule],
    );
    final sonarrId = await app.add(sonarr, movies ? 'Films' : 'Shows');
    final seerrId = withSeerr ? await app.add(seerrModule, 'Requests') : null;
    library.items = movies
        ? films?.call(sonarrId) ?? const []
        : shows?.call(sonarrId) ?? const [];
    final router = createRouter(app.services.modules);
    addTearDown(router.dispose);
    return DiscoverHarness._(
      app,
      sonarrId,
      seerrId,
      seerr,
      lookup,
      library,
      router,
    );
  }

  Future<void> pump(
    WidgetTester tester, {
    double? textScale,
    Duration ttl = discoverCacheTtl,
    String? at,
    bool trueBlack = false,
    List<Override> overrides = const [],
  }) async {
    router.go(at ?? serviceDiscoverLocation(sonarrId));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(app.services),
          discoverCacheTtlProvider.overrideWithValue(ttl),
          ...overrides,
        ],
        retry: (_, _) => null,
        child: MaterialApp.router(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          themeMode: trueBlack ? ThemeMode.dark : ThemeMode.system,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: textScale == null
                ? MediaQuery.of(context)
                : MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          routerConfig: router,
        ),
      ),
    );
    await settle(tester);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}
