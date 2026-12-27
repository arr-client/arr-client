library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/app/slots/detail_refresh.dart';
import 'package:arr_client/app/slots/detail_slots.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:arr_client/features/discover/discover_quick_sheet.dart';
import 'package:arr_client/features/discover/discover_rails_data.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart';
import '../../text_fits.dart';
import '../home/services_strip_test.dart' show noon;
import '../home/support.dart' show ArtworkSpy, HomeHarness;
import 'support.dart' as plain;
import 'tab_support.dart';

final _noon = DateTime(2026, 12, 24, 12);

const _rated = 'Plain Film';
const _asked = 'Asked Film';

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

ImageProvider<Object> _unwrap(ImageProvider<Object> provider) =>
    provider is ResizeImage ? _unwrap(provider.imageProvider) : provider;

bool _network(ImageProvider<Object>? provider) =>
    provider != null && _unwrap(provider) is NetworkImage;

bool _fromNetwork(Widget widget) => switch (widget) {
  Image() => _network(widget.image),
  FadeInImage() => _network(widget.image) || _network(widget.placeholder),
  DecoratedBox(decoration: final BoxDecoration decoration) => _network(
    decoration.image?.image,
  ),
  _ => false,
};

class _Setup {
  const _Setup({
    this.size = const Size(400, 800),
    this.scale = 1,
    this.trueBlack = false,
    this.artwork = true,
    this.permissions,
    this.sessionFailure,
    this.request = true,
    this.clock,
  });

  final Size size;
  final double scale;
  final bool trueBlack;
  final bool artwork;
  final Set<ServicePermission>? permissions;
  final ServiceFailure? sessionFailure;
  final bool request;
  final DateTime Function()? clock;
}

abstract class _Run {
  GoRouter get router;

  Finder card(String title);

  Finder get scroller;

  int get sessionReads;

  ArtworkSpy get spy;

  Future<void> reveal(WidgetTester tester, String title);

  Future<void> makeStale(WidgetTester tester);

  Future<void> stop(WidgetTester tester);
}

class _Place {
  const _Place(
    this.name,
    this.start, {
    this.held = false,
    this.overview = false,
    this.unknown = false,
    this.asked = true,
  });

  final String name;

  final Future<_Run> Function(WidgetTester tester, _Setup setup) start;

  final bool held;

  final bool overview;

  final bool unknown;

  final bool asked;
}

SessionUser _user(Set<ServicePermission>? permissions) => SessionUser(
  id: 1,
  name: 'Me',
  permissions:
      permissions ??
      const {
        ServicePermission.requestMovies,
        ServicePermission.requestSeries,
        ServicePermission.autoApproveMovies,
        ServicePermission.autoApproveSeries,
      },
);

class _TabRun implements _Run {
  _TabRun(this.home, this.fail, this.spy);

  final TabHarness home;
  final void Function() fail;

  @override
  GoRouter get router => home.router;

  @override
  final ArtworkSpy spy;

  @override
  Finder card(String title) => find
      .ancestor(
        of: find.text(title, skipOffstage: false),
        matching: find.byType(PosterCard, skipOffstage: false),
      )
      .first;

  @override
  Finder get scroller => find
      .descendant(
        of: find.byType(DiscoverBrowse),
        matching: find.byType(Scrollable),
      )
      .first;

  @override
  int get sessionReads => home.seerr.sessionReads;

  @override
  Future<void> reveal(WidgetTester tester, String title) async {
    for (var drag = 0; drag < 100; drag++) {
      if (find.text(title).evaluate().isNotEmpty) break;
      await tester.drag(scroller, const Offset(0, -300));
      await tester.pump();
    }
    await tester.ensureVisible(card(title));
    await tester.pump();
  }

  @override
  Future<void> makeStale(WidgetTester tester) async {
    fail();
    unawaited(
      tester
          .state<RefreshIndicatorState>(
            find.descendant(
              of: find.byType(DiscoverBrowse),
              matching: find.byType(RefreshIndicator),
            ),
          )
          .show(),
    );
    await tester.pump();
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
  }

  @override
  Future<void> stop(WidgetTester tester) => home.stop(tester);
}

Future<_Run> _startBecause(WidgetTester tester, _Setup setup) async {
  final library = FakeLibrary();
  final home = await TabHarness.start(
    tester,
    size: setup.size,
    seed: (seerr) {
      seerr
        ..sessionUser = _user(setup.permissions)
        ..sessionFailure = setup.sessionFailure
        ..pages[DiscoveryCategory.trending] = tabPage([
          entry(1, 'Rated Trending', rating: 7.2),
        ])
        ..related_[100] = tabPage([
          entry(
            4,
            _rated,
            rating: 7.4,
            poster: 'plain',
            overview: 'A film about a desert.',
          ),
          entry(3, _asked, requestStatus: RequestStatus.pending),
        ]);
    },
    libraries: [
      (name: 'Radarr', category: ModuleCategory.movies, library: library),
    ],
  );
  library.items = [
    plain.film(home.libraryIds['Radarr']!, 1, 'Owned One', tmdb: 100),
  ];
  if (!setup.artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  final spy = ArtworkSpy();
  await home.pump(
    tester,
    now: _noon,
    textScale: setup.scale,
    trueBlack: setup.trueBlack,
    clock: setup.clock,
    overrides: [spy.override],
  );
  return _TabRun(home, () => library.failure = const Unreachable(), spy);
}

Future<_Run> _startDiscover(WidgetTester tester, _Setup setup) async {
  final home = await TabHarness.start(
    tester,
    size: setup.size,
    seed: (seerr) {
      seerr
        ..sessionUser = _user(setup.permissions)
        ..sessionFailure = setup.sessionFailure
        ..pages[DiscoveryCategory.trending] = tabPage([
          entry(
            4,
            _rated,
            rating: 7.4,
            poster: 'plain',
            overview: 'A film about a desert.',
          ),
          entry(3, _asked, requestStatus: RequestStatus.pending),
        ]);
    },
  );
  if (!setup.artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  final spy = ArtworkSpy();
  await home.pump(
    tester,
    now: _noon,
    textScale: setup.scale,
    trueBlack: setup.trueBlack,
    clock: setup.clock,
    overrides: [spy.override],
  );
  return _TabRun(
    home,
    () =>
        home.seerr.pages[DiscoveryCategory.trending] = const Err(Unreachable()),
    spy,
  );
}

class _HomeSeerrModule extends FakeModule {
  _HomeSeerrModule(this.seerr)
    : super(
        'seerr',
        offers: const {CapabilityKind.discovery, CapabilityKind.request},
        category: ModuleCategory.requests,
        permissions: TabHarness.browsing,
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

class _HomeRun implements _Run {
  _HomeRun(this.tester, this.home, this.seerr, this.spy, this.semantics);

  final SemanticsHandle semantics;
  final WidgetTester tester;
  final HomeHarness home;
  final TabSeerr seerr;

  @override
  final ArtworkSpy spy;

  @override
  GoRouter get router => GoRouter.of(
    tester.element(find.byType(Navigator, skipOffstage: false).first),
  );

  @override
  Finder card(String title) => find
      .ancestor(
        of: find.text(title, skipOffstage: false),
        matching: find.byType(PosterCard, skipOffstage: false),
      )
      .first;

  @override
  Finder get scroller => find
      .descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      )
      .first;

  @override
  int get sessionReads => seerr.sessionReads;

  @override
  Future<void> reveal(WidgetTester tester, String title) async {
    for (var drag = 0; drag < 100; drag++) {
      if (find.text(title).evaluate().isNotEmpty) break;
      await tester.drag(scroller, const Offset(0, -300));
      await tester.pump();
    }
    await tester.ensureVisible(card(title));
    await tester.pump();
  }

  @override
  Future<void> makeStale(WidgetTester tester) async {
    seerr.pages[DiscoveryCategory.trending] = const Err(Unreachable());
    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await tester.pumpAndSettle();
  }

  @override
  Future<void> stop(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 11));
    await home.app.stop(tester);
    semantics.dispose();
  }
}

Future<_Run> _startHome(WidgetTester tester, _Setup setup) async {
  final semantics = tester.ensureSemantics();
  final seerr = TabSeerr()
    ..sessionUser = _user(setup.permissions)
    ..sessionFailure = setup.sessionFailure
    ..pages[DiscoveryCategory.trending] = tabPage([
      entry(
        4,
        _rated,
        rating: 7.4,
        poster: 'plain',
        overview: 'A film about a desert.',
      ),
    ]);
  final module = _HomeSeerrModule(seerr);
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: setup.size,
    offers: const {
      CapabilityKind.calendar,
      CapabilityKind.health,
      CapabilityKind.queue,
      CapabilityKind.wanted,
      CapabilityKind.library,
      CapabilityKind.lookup,
      CapabilityKind.history,
    },
    extra: [module],
  );
  home.airing('Films', 'Night Show', DateTime(2026, 11, 26, 20, 30));
  await home.app.add(module, 'Requests');
  if (!setup.artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  final spy = ArtworkSpy();
  await home.pump(
    tester,
    textScale: setup.scale,
    trueBlack: setup.trueBlack,
    clock: setup.clock,
    overrides: [spy.override],
  );
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  final run = _HomeRun(tester, home, seerr, spy, semantics);
  await run.reveal(tester, _rated);
  return run;
}

class _LikeSeerr extends plain.FakeSeerr implements RequestProvider {
  SessionUser user = _user(null);
  ServiceFailure? sessionFailure;
  var sessionReads = 0;

  @override
  ServiceResult<SessionUser> session() async {
    sessionReads++;
    final failure = sessionFailure;
    return failure == null ? Ok(user) : Err(failure);
  }

  @override
  ModuleRoute requestRoute(DiscoveryTitle title, {required bool is4k}) =>
      ModuleRoute(
        instanceId: instanceId,
        path: 'seerr/items/request-${title.tmdbId}',
      );
}

class _Films extends FakeModule {
  _Films(FakeLibrary library)
    : super('films', offers: {CapabilityKind.library}, library: (_) => library);

  @override
  List<ModuleScreen> routes() => [
    ModuleScreen(
      path: 'films/detail/:kind/:itemId',
      builder: (context, instance, parameters) {
        final item = ItemRef(
          instanceId: instance.instance.id,
          kind: MediaKind.values.byName(parameters['kind']!),
          remoteId: int.parse(parameters['itemId']!),
        );
        return Scaffold(
          appBar: AppBar(
            actions: [
              Builder(
                builder: (context) => IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh',
                  onPressed: () => DetailSlotScope.refresh(context, item),
                ),
              ),
            ],
          ),
          body: ListView(
            key: const Key('page'),
            children: [
              const SizedBox(key: Key('top'), height: 1500),
              DetailSlot(
                DetailSlotName.moreLikeThis,
                item: item,
                tmdbId: int.tryParse(parameters['tmdb'] ?? ''),
              ),
              const SizedBox(key: Key('end'), height: 48),
            ],
          ),
        );
      },
    ),
    ModuleScreen(
      path: 'films/held/:itemId',
      builder: (context, instance, parameters) =>
          Scaffold(body: Text('Library page ${parameters['itemId']}')),
    ),
  ];
}

class _SeerrModule extends FakeModule {
  _SeerrModule(this.seerr, {required bool request})
    : _request = request,
      super(
        'seerr',
        offers: {CapabilityKind.discovery, if (request) CapabilityKind.request},
        category: ModuleCategory.requests,
      );

  final _LikeSeerr seerr;

  final bool _request;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    seerr.instanceId = context.instance.id;
    final Capability? found = switch (T) {
      const (DiscoveryProvider) => seerr,
      const (RequestProvider) when _request => seerr,
      _ => null,
    };
    return found as T?;
  }

  @override
  List<ModuleScreen> routes() => [
    ModuleScreen(
      path: 'seerr/items/:itemId',
      builder: (context, instance, parameters) =>
          Scaffold(body: Text('Seerr ${parameters['itemId']}')),
    ),
  ];
}

class _LikeRun implements _Run {
  _LikeRun(this.app, this.seerr, this.router, this.spy, this.filmsId);

  final TestApp app;
  final _LikeSeerr seerr;
  final String filmsId;

  @override
  final GoRouter router;

  @override
  final ArtworkSpy spy;

  @override
  Finder card(String title) => find
      .ancestor(
        of: find.text(title, skipOffstage: false),
        matching: find.byType(PosterCard, skipOffstage: false),
      )
      .first;

  @override
  Finder get scroller => find
      .descendant(
        of: find.byKey(const Key('page')),
        matching: find.byType(Scrollable),
      )
      .first;

  @override
  int get sessionReads => seerr.sessionReads;

  Future<void> step(WidgetTester tester) async {
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> toEnd(WidgetTester tester) async {
    await tester.drag(find.byKey(const Key('page')), const Offset(0, -3000));
    await step(tester);
  }

  @override
  Future<void> reveal(WidgetTester tester, String title) async {
    await tester.ensureVisible(card(title));
    await tester.pump();
  }

  @override
  Future<void> makeStale(WidgetTester tester) async {
    seerr.similars[603] = const Err(ServerError(statusCode: 500));
    await tester.tap(find.byIcon(Icons.refresh));
    await step(tester);
    await toEnd(tester);
  }

  @override
  Future<void> stop(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 11));
    await app.stop(tester);
  }
}

DiscoveryTitle _like(
  int id,
  String name, {
  Availability availability = Availability.unknown,
  RequestStatus? requested,
  String? poster,
  double? rating,
  String? overview,
}) => entry(
  id,
  name,
  availability: availability,
  requestStatus: requested,
  poster: poster,
  rating: rating,
  overview: overview,
);

Future<_Run> _startLike(WidgetTester tester, _Setup setup) async {
  useScreenSize(tester, setup.size.width, setup.size.height);
  useTextScale(tester, setup.scale);
  final library = FakeLibrary();
  final seerr = _LikeSeerr()
    ..user = _user(setup.permissions)
    ..sessionFailure = setup.sessionFailure;
  final films = _Films(library);
  final module = _SeerrModule(seerr, request: setup.request);
  final app = await TestApp.start(tester, modules: [films, module]);
  final filmsId = await app.add(films, 'Films');
  await app.add(module, 'Seerr');
  if (!setup.artwork) {
    await app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  library.route = (ref) => ModuleRoute(
    instanceId: ref.instanceId,
    path: 'films/held/${ref.remoteId}',
  );
  library.items = [
    Movie(
      ref: ItemRef(instanceId: filmsId, kind: MediaKind.movie, remoteId: 41),
      title: 'Held Film',
      sortTitle: 'held film',
      monitored: true,
      state: ItemState.missing,
      ids: const MovieIds(tmdb: 7),
    ),
  ];
  seerr.similars[603] = plain.pageOf([
    _like(
      4,
      _rated,
      rating: 7.4,
      poster: 'plain',
      overview: 'A film about a desert.',
    ),
    _like(3, _asked, requested: RequestStatus.pending),
    _like(1, 'Dune Night', availability: Availability.available),
    _like(6, 'Blocked Film', availability: Availability.blocklisted),
    _like(7, 'Held Film'),
  ]);
  final spy = ArtworkSpy();
  final router = createRouter(app.services.modules);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appServicesProvider.overrideWithValue(app.services),
        spy.override,
        clockProvider.overrideWithValue(setup.clock ?? () => _noon),
      ],
      retry: (_, _) => null,
      child: Consumer(
        builder: (context, ref, _) => MaterialApp.router(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: setup.trueBlack),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
          builder: (context, child) => DetailSlotScope(
            builder: buildDetailSlot,
            onRefresh: (item) =>
                ref.read(detailRefreshProvider(item).notifier).ask(),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await settle(tester);
  final run = _LikeRun(app, seerr, router, spy, filmsId);
  await run.step(tester);
  unawaited(
    router.push<void>('/instances/$filmsId/films/detail/movie/7?tmdb=603'),
  );
  await run.step(tester);
  await run.toEnd(tester);
  return run;
}

Finder _sheet() => find.byType(DiscoverQuickSheet);

Finder _inSheet(Finder finder) =>
    find.descendant(of: _sheet(), matching: finder);

Finder _request() => _inSheet(find.widgetWithText(FilledButton, 'Request'));

Finder _openText() => _inSheet(find.text('Open page'));

Finder _openButton() => find
    .ancestor(
      of: _openText(),
      matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
    )
    .first;

Future<void> _rebuild(WidgetTester tester) async {
  for (final element in tester.allElements) {
    element.markNeedsBuild();
  }
  await tester.pump();
}

Future<void> _afterSheet(WidgetTester tester) async {
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _longPress(WidgetTester tester, _Run run, String title) async {
  await run.reveal(tester, title);
  await tester.longPress(run.card(title));
  await _afterSheet(tester);
}

Map<String, int> _actions(WidgetTester tester, String title) {
  final data = tester
      .getSemantics(find.bySemanticsLabel(RegExp('^$title')))
      .getSemanticsData();
  return {
    for (final id in data.customSemanticsActionIds ?? const <int>[])
      CustomSemanticsAction.getAction(id)!.label!: id,
  };
}

final _places = [
  _Place('the Discover rails', _startDiscover, overview: true),
  _Place('the Because you have rail', _startBecause, unknown: true),
  _Place(
    'the Home Trending now rail',
    _startHome,
    overview: true,
    asked: false,
  ),
  _Place(
    'the More like this rail of a title page',
    _startLike,
    held: true,
    overview: true,
  ),
];

void main() {
  for (final place in _places) {
    group(place.name, () {
      testWidgets('a long press opens the sheet with what the rail knows', (
        tester,
      ) async {
        final run = await place.start(tester, const _Setup());
        expect(_sheet(), findsNothing);
        expect(run.sessionReads, 0);

        await _longPress(tester, run, _rated);

        expect(_sheet(), findsOneWidget);
        expect(_inSheet(find.text(_rated)), findsWidgets);
        expect(_inSheet(find.text('7.4')), findsOneWidget);
        expect(
          _inSheet(find.text('A film about a desert.')),
          place.overview ? findsOneWidget : findsNothing,
        );
        expect(_inSheet(find.byType(ArtworkPoster)), findsOneWidget);
        expect(
          _inSheet(find.text('Not requested yet')),
          place.unknown ? findsNothing : findsOneWidget,
        );
        expect(
          _inSheet(find.text('State not known here')),
          place.unknown ? findsOneWidget : findsNothing,
        );
        expect(
          _inSheet(find.byIcon(Icons.help_outline)),
          place.unknown ? findsOneWidget : findsNothing,
        );
        expect(
          _inSheet(find.byIcon(Icons.add_circle_outline)),
          place.unknown ? findsNothing : findsOneWidget,
        );
        expect(_request(), findsOneWidget);
        expect(_openText(), findsOneWidget);
        expect(run.sessionReads, 1);
        await run.stop(tester);
      });

      testWidgets('Request opens the request form once', (tester) async {
        final run = await place.start(tester, const _Setup());

        await _longPress(tester, run, _rated);
        await tester.tap(_request());
        await _afterSheet(tester);

        expect(find.textContaining('request-4'), findsOneWidget);
        expect(_sheet(), findsNothing);
        expect(run.sessionReads, 1);
        run.router.pop();
        await _afterSheet(tester);
        expect(find.textContaining('request-4'), findsNothing);
        expect(run.card(_rated), findsOneWidget);
        await run.stop(tester);
      });

      testWidgets('Open page opens the title page', (tester) async {
        final run = await place.start(tester, const _Setup());

        await _longPress(tester, run, _rated);
        await tester.tap(_openText());
        await _afterSheet(tester);

        expect(find.textContaining('title-4'), findsOneWidget);
        expect(_sheet(), findsNothing);
        await run.stop(tester);
      });

      testWidgets('a tap still opens the page and not the sheet', (
        tester,
      ) async {
        final run = await place.start(tester, const _Setup());

        await run.reveal(tester, _rated);
        await tester.tap(run.card(_rated));
        await _afterSheet(tester);

        expect(find.textContaining('title-4'), findsOneWidget);
        expect(_sheet(), findsNothing);
        await run.stop(tester);
      });

      if (place.asked) {
        testWidgets(
          'a requested title says so in words and offers no Request',
          (tester) async {
            final run = await place.start(tester, const _Setup());

            await _longPress(tester, run, _asked);

            expect(_inSheet(find.text('Requested')), findsOneWidget);
            expect(_inSheet(find.byIcon(Icons.hourglass_top)), findsOneWidget);
            expect(
              _inSheet(
                find.text('Already requested. Open the page to follow it.'),
              ),
              findsOneWidget,
            );
            expect(_request(), findsNothing);
            expect(_openText(), findsOneWidget);
            expect(run.sessionReads, 0);
            await run.stop(tester);
          },
        );
      }

      testWidgets('an account that may not request is offered Open page only', (
        tester,
      ) async {
        final run = await place.start(
          tester,
          const _Setup(permissions: <ServicePermission>{}),
        );

        await _longPress(tester, run, _rated);

        expect(
          _inSheet(find.textContaining('Your account may not request this')),
          findsOneWidget,
        );
        expect(_request(), findsNothing);
        expect(_openText(), findsOneWidget);
        await run.stop(tester);
      });

      testWidgets('an account that cannot be read says so and lets the form '
          'decide', (tester) async {
        final run = await place.start(
          tester,
          const _Setup(sessionFailure: Unreachable()),
        );

        await _longPress(tester, run, _rated);

        expect(
          _inSheet(find.textContaining('Could not read your account')),
          findsOneWidget,
        );
        expect(_request(), findsOneWidget);
        await run.stop(tester);
      });

      testWidgets('an old shelf does not offer Request and says why', (
        tester,
      ) async {
        final run = await place.start(tester, const _Setup());
        await run.makeStale(tester);
        await run.reveal(tester, _rated);
        expect(_actions(tester, _rated).keys, ['Quick look']);

        await _longPress(tester, run, _rated);

        expect(
          _inSheet(find.textContaining('read a while ago')),
          findsOneWidget,
        );
        expect(_request(), findsNothing);
        expect(_openText(), findsOneWidget);
        expect(run.sessionReads, 0);
        await run.stop(tester);
      });

      testWidgets('a fresh shelf offers Request', (tester) async {
        final run = await place.start(tester, const _Setup());

        expect(_actions(tester, _rated).keys, ['Request']);
        await run.stop(tester);
      });

      testWidgets('a shelf is fresh at 15 minutes and old a second later', (
        tester,
      ) async {
        var later = Duration.zero;
        final run = await place.start(
          tester,
          _Setup(clock: () => _noon.add(later)),
        );
        expect(_actions(tester, _rated).keys, ['Request']);

        later = discoverRailStale;
        await _rebuild(tester);
        await run.reveal(tester, _rated);
        expect(_actions(tester, _rated).keys, ['Request']);

        later = discoverRailStale + const Duration(seconds: 1);
        await _rebuild(tester);
        await run.reveal(tester, _rated);
        expect(_actions(tester, _rated).keys, ['Quick look']);
        await run.stop(tester);
      });

      testWidgets('the poster has a screen reader action for the sheet', (
        tester,
      ) async {
        final run = await place.start(tester, const _Setup());

        final labels = _actions(tester, _rated);
        expect(labels.keys, ['Request']);
        if (place.asked) {
          expect(_actions(tester, _asked).keys, ['Quick look']);
        } else {
          await run.makeStale(tester);
          await run.reveal(tester, _rated);
          expect(_actions(tester, _rated).keys, ['Quick look']);
          await run.stop(tester);
          return;
        }
        final data = tester
            .getSemantics(find.bySemanticsLabel(RegExp('^$_rated')))
            .getSemanticsData();
        expect(data.hasAction(SemanticsAction.longPress), isTrue);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
        tester.semantics.performAction(
          find.semantics.byPredicate(
            (node) =>
                node.label.startsWith(_rated) &&
                (node.getSemanticsData().customSemanticsActionIds?.isNotEmpty ??
                    false),
          ),
          SemanticsAction.customAction,
          args: labels['Request'],
        );
        await _afterSheet(tester);

        expect(_sheet(), findsOneWidget);
        expect(_request(), findsOneWidget);
        await run.stop(tester);
      });

      testWidgets('with artwork off the sheet asks for no picture at all', (
        tester,
      ) async {
        final counter = _CountingHttp();
        final previous = HttpOverrides.current;
        HttpOverrides.global = counter;
        addTearDown(() => HttpOverrides.global = previous);
        final run = await place.start(tester, const _Setup(artwork: false));

        await _longPress(tester, run, _rated);

        expect(_sheet(), findsOneWidget);
        expect(_inSheet(find.byType(ArtworkPoster)), findsOneWidget);
        expect(_inSheet(find.byType(Image, skipOffstage: false)), findsNothing);
        expect(
          find.byWidgetPredicate(_fromNetwork, skipOffstage: false),
          findsNothing,
        );
        expect(run.spy.served, isEmpty);
        expect(counter.clients, 0);
        await run.stop(tester);
      });

      for (final (mode, dark, black) in [
        ('light', false, false),
        ('dark', true, false),
        ('true black', true, true),
      ]) {
        for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
          testWidgets('the sheet at 320 dp and ${scale * 100}% text in $mode '
              'fits and is accessible', (tester) async {
            tester.platformDispatcher.platformBrightnessTestValue = dark
                ? Brightness.dark
                : Brightness.light;
            addTearDown(
              tester.platformDispatcher.clearPlatformBrightnessTestValue,
            );
            final run = await place.start(
              tester,
              _Setup(
                size: const Size(320, 640),
                scale: scale,
                trueBlack: black,
              ),
            );

            await _longPress(tester, run, _rated);

            expect(tester.takeException(), isNull);
            expect(_request(), findsOneWidget);
            expectTextFits(
              find.descendant(of: _sheet(), matching: find.byType(RichText)),
            );
            for (final button in [_request(), _openButton()]) {
              expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
              expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
            }
            await expectAccessibleThroughout(
              tester,
              scrollable: _inSheet(find.byType(Scrollable)).first,
              bothThemes: false,
            );
            expectColourNotAlone(tester);
            for (var drag = 0; drag < 30; drag++) {
              if (tester.getBottomLeft(_openButton()).dy <= 640) break;
              await tester.drag(
                _inSheet(find.byType(Scrollable)).first,
                const Offset(0, -100),
              );
              await tester.pump();
            }
            expect(
              tester.getBottomLeft(_openButton()).dy,
              lessThanOrEqualTo(640),
            );
            await run.stop(tester);
          });
        }
      }

      if (place.held) {
        testWidgets('a title the library holds shows its state and offers '
            'Open page only', (tester) async {
          final run = await place.start(tester, const _Setup());
          await run.reveal(tester, 'Held Film');
          expect(_actions(tester, 'Held Film').keys, ['Quick look']);

          await _longPress(tester, run, 'Held Film');

          expect(_inSheet(find.text('Missing')), findsOneWidget);
          expect(_inSheet(find.byIcon(Icons.error_outline)), findsOneWidget);
          expect(
            _inSheet(
              find.text('Already in your library. Open the page to see it.'),
            ),
            findsOneWidget,
          );
          expect(_request(), findsNothing);
          expect(_inSheet(find.text('Not requested yet')), findsNothing);
          expect(run.sessionReads, 0);
          await tester.tap(_openText());
          await _afterSheet(tester);
          expect(find.text('Library page 41'), findsOneWidget);
          await run.stop(tester);
        });

        testWidgets('a title the library holds is not offered Save for '
            'later, while one it does not hold is', (tester) async {
          final run = await place.start(tester, const _Setup());

          await _longPress(tester, run, 'Held Film');

          expect(_inSheet(find.text('Save for later')), findsNothing);
          expect(_inSheet(find.text('Remove from saved')), findsNothing);
          await tester.tapAt(const Offset(10, 10));
          await _afterSheet(tester);

          await _longPress(tester, run, _rated);

          expect(_inSheet(find.text('Save for later')), findsOneWidget);
          await run.stop(tester);
        });

        testWidgets('a blocklisted title says so and offers Open page only', (
          tester,
        ) async {
          final run = await place.start(tester, const _Setup());

          await _longPress(tester, run, 'Blocked Film');

          expect(
            _inSheet(
              find.text(
                'Seerr blocks requests for this title. Open the page to see '
                'why.',
              ),
            ),
            findsOneWidget,
          );
          expect(_request(), findsNothing);
          await run.stop(tester);
        });

        testWidgets('an available title says so and offers Open page only', (
          tester,
        ) async {
          final run = await place.start(tester, const _Setup());

          await _longPress(tester, run, 'Dune Night');

          expect(_inSheet(find.text('Available')), findsOneWidget);
          expect(_inSheet(find.byIcon(Icons.check_circle)), findsOneWidget);
          expect(_request(), findsNothing);
          await run.stop(tester);
        });

        testWidgets('an old rail that is being read again does not offer '
            'Request', (tester) async {
          var later = Duration.zero;
          final run = await place.start(
            tester,
            _Setup(clock: () => _noon.add(later)),
          ) as _LikeRun;
          later = const Duration(minutes: 20);
          final gate = Completer<void>();
          run.seerr.gate = gate;
          await tester.tap(find.byIcon(Icons.refresh));
          await run.step(tester);
          await run.toEnd(tester);

          await _longPress(tester, run, _rated);

          expect(_sheet(), findsOneWidget);
          expect(_request(), findsNothing);
          expect(
            _inSheet(find.textContaining('read a while ago')),
            findsOneWidget,
          );
          gate.complete();
          await run.step(tester);
          await run.stop(tester);
        });

        testWidgets('a profile without a request source offers Open only', (
          tester,
        ) async {
          final run = await place.start(tester, const _Setup(request: false));

          expect(_actions(tester, _rated).keys, ['Quick look']);
          await _longPress(tester, run, _rated);

          expect(_sheet(), findsOneWidget);
          expect(_request(), findsNothing);
          expect(_openText(), findsOneWidget);
          expect(run.sessionReads, 0);
          await run.stop(tester);
        });
      }
    });
  }
}
