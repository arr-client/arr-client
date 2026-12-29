library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/app/slots/detail_refresh.dart';
import 'package:arr_client/app/slots/detail_slots.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../features/discover/support.dart';
import '../../features/home/support.dart' show ArtworkSpy;
import '../fake_library.dart';
import '../support.dart';

const _heading = 'More like this';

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
  _SeerrModule(this.seerr)
    : super(
        'seerr',
        offers: {CapabilityKind.discovery},
        category: ModuleCategory.requests,
      );

  final FakeSeerr seerr;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DiscoveryProvider) => seerr..instanceId = context.instance.id,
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

MediaImage _art(int id) => MediaImage(
  type: MediaImageType.poster,
  remoteUrl: Uri.parse('https://image.tmdb.org/t/p/w342/$id.jpg'),
);

DiscoveryTitle _like(
  int id,
  String name, {
  DiscoveryMediaType type = DiscoveryMediaType.movie,
  Availability availability = Availability.unknown,
  RequestStatus? requested,
}) => DiscoveryTitle(
  tmdbId: id,
  mediaType: type,
  title: name,
  year: 2020,
  poster: _art(id),
  availability: availability,
  availability4k: Availability.unknown,
  requestStatus: requested,
  rating: 7.5,
);

bool _fetchesFromNetwork(Image image) {
  var provider = image.image;
  while (provider is ResizeImage) {
    provider = provider.imageProvider;
  }
  return provider is NetworkImage;
}

Movie _held(String filmsId, int remoteId, String name, int tmdb) => Movie(
  ref: ItemRef(instanceId: filmsId, kind: MediaKind.movie, remoteId: remoteId),
  title: name,
  sortTitle: name.toLowerCase(),
  monitored: true,
  state: ItemState.missing,
  ids: MovieIds(tmdb: tmdb),
);

class _Run {
  _Run(
    this.app,
    this.seerr,
    this.router,
    this.spy,
    this.filmsId,
    this.seerrModule,
  );

  final FakeModule seerrModule;
  final TestApp app;
  final FakeSeerr seerr;
  final GoRouter router;
  final ArtworkSpy spy;
  final String filmsId;
}

Future<_Run> _start(
  WidgetTester tester, {
  bool withSeerr = true,
  bool artwork = false,
  double scale = 1,
  Size size = const Size(400, 800),
  DateTime Function()? clock,
  void Function(FakeSeerr seerr, FakeLibrary library, String filmsId)? setUp,
}) async {
  useScreenSize(tester, size.width, size.height);
  useTextScale(tester, scale);
  final library = FakeLibrary();
  final seerr = FakeSeerr();
  final films = _Films(library);
  final seerrModule = _SeerrModule(seerr);
  final app = await TestApp.start(tester, modules: [films, seerrModule]);
  final filmsId = await app.add(films, 'Films');
  if (withSeerr) await app.add(seerrModule, 'Seerr');
  if (!artwork) {
    await app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  library.route = (ref) => ModuleRoute(
    instanceId: ref.instanceId,
    path: 'films/held/${ref.remoteId}',
  );
  setUp?.call(seerr, library, filmsId);
  final spy = ArtworkSpy();
  final router = createRouter(app.services.modules);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appServicesProvider.overrideWithValue(app.services),
        spy.override,
        if (clock != null) clockProvider.overrideWithValue(clock),
      ],
      retry: (_, _) => null,
      child: Consumer(
        builder: (context, ref, _) => MaterialApp.router(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(),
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
  await _step(tester);
  return _Run(app, seerr, router, spy, filmsId, seerrModule);
}

Future<void> _stop(WidgetTester tester, _Run run) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 11));
  await run.app.stop(tester);
}

Future<void> _step(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _open(
  WidgetTester tester,
  _Run run,
  MediaKind kind,
  int id, {
  int? tmdb,
}) async {
  unawaited(
    run.router.push<void>(
      '/instances/${run.filmsId}/films/detail/${kind.name}/$id'
      '${tmdb == null ? '' : '?tmdb=$tmdb'}',
    ),
  );
  await _step(tester);
}

Future<void> _toEnd(WidgetTester tester) async {
  await tester.drag(find.byKey(const Key('page')), const Offset(0, -3000));
  await _step(tester);
}

Finder get _scroller => find
    .descendant(
      of: find.byKey(const Key('page')),
      matching: find.byType(Scrollable),
    )
    .first;

PosterCard _card(WidgetTester tester, String name) => tester.widget<PosterCard>(
  find.ancestor(of: find.text(name), matching: find.byType(PosterCard)).first,
);

void main() {
  testWidgets('does not ask Seerr until the end of the page is near', (
    tester,
  ) async {
    final run = await _start(
      tester,
      setUp: (seerr, _, _) =>
          seerr.similars[603] = pageOf([_like(1, 'Alpha'), _like(2, 'Beta')]),
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);

    expect(find.byKey(const Key('top')), findsOneWidget);
    expect(run.seerr.count('similar 603'), 0);
    expect(find.text(_heading), findsNothing);

    await _toEnd(tester);

    expect(run.seerr.count('similar 603'), 1);
    expect(find.text(_heading), findsOneWidget);
    expect(find.text('Alpha'), findsWidgets);
    await _stop(tester, run);
  });

  testWidgets('asks for the TMDB id of a series as a series', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr, _, _) => seerr
        ..similars[603] = pageOf([_like(1, 'Alpha')])
        ..similars[1399] = pageOf([
          _like(2, 'Beta', type: DiscoveryMediaType.series),
        ]),
    );

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);
    await _toEnd(tester);

    expect(run.seerr.similarRefs, [
      const DiscoveryRef(mediaType: DiscoveryMediaType.series, tmdbId: 1399),
    ]);
    expect(find.text('Beta'), findsWidgets);
    await _stop(tester, run);
  });

  testWidgets('shows nothing and asks nothing without Seerr', (tester) async {
    final run = await _start(tester, withSeerr: false);

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(find.text(_heading), findsNothing);
    expect(find.text('Try again'), findsNothing);
    expect(find.byKey(const Key('end'), skipOffstage: false), findsOneWidget);
    expect(run.seerr.asked, isEmpty);
    await _stop(tester, run);
  });

  testWidgets('asks nothing for a title without a TMDB id', (tester) async {
    final run = await _start(tester);

    await _open(tester, run, MediaKind.movie, 7);
    await _toEnd(tester);

    expect(run.seerr.asked, ['trending']);
    expect(find.text(_heading), findsNothing);
    await _stop(tester, run);
  });

  testWidgets('asks nothing for a TMDB id that is not positive', (
    tester,
  ) async {
    final run = await _start(tester);

    await _open(tester, run, MediaKind.movie, 7, tmdb: 0);
    await _toEnd(tester);

    expect(run.seerr.asked, ['trending']);
    expect(find.text(_heading), findsNothing);
    await _stop(tester, run);
  });

  testWidgets('shows nothing when Seerr lists nothing similar', (tester) async {
    final run = await _start(tester);

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(run.seerr.count('similar 603'), 1);
    expect(find.text(_heading), findsNothing);
    expect(find.text('Try again'), findsNothing);
    await _stop(tester, run);
  });

  testWidgets('leaves the title itself out of the rail', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr, _, _) => seerr.similars[603] = pageOf([
        _like(603, 'Itself'),
        _like(1, 'Alpha'),
      ]),
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(find.text('Itself'), findsNothing);
    expect(find.text('Alpha'), findsWidgets);
    await _stop(tester, run);
  });

  testWidgets('says what the list is and what is sent, never "for you"', (
    tester,
  ) async {
    final run = await _start(
      tester,
      setUp: (seerr, _, _) => seerr.similars[603] = pageOf([_like(1, 'Alpha')]),
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(
      find.text(
        "Titles Seerr lists as similar. Only this title's TMDB id is sent, "
        'and only to your own Seerr.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('for you'), findsNothing);
    expect(find.textContaining('Recommended'), findsNothing);
    await _stop(tester, run);
  });

  testWidgets('a held title wears the state of its library and opens it, a '
      'requested one says Requested, others wear nothing', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr, library, filmsId) {
        library.items = [_held(filmsId, 41, 'Alpha', 1)];
        seerr.similars[603] = pageOf([
          _like(1, 'Alpha', availability: Availability.available),
          _like(2, 'Beta', requested: RequestStatus.pending),
          _like(3, 'Gamma'),
        ]);
      },
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(_card(tester, 'Alpha').chip?.label, 'Missing');
    expect(_card(tester, 'Alpha').chip?.icon, Icons.error_outline);
    expect(_card(tester, 'Beta').chip?.label, 'Requested');
    expect(_card(tester, 'Beta').chip?.icon, Icons.hourglass_top);
    expect(_card(tester, 'Gamma').chip, isNull);

    await tester.tap(find.text('Beta').first);
    await _step(tester);
    expect(find.text('Seerr title-2'), findsOneWidget);
    run.router.pop();
    await _step(tester);

    await tester.tap(find.text('Alpha').first);
    await _step(tester);
    expect(find.text('Library page 41'), findsOneWidget);
    await _stop(tester, run);
  });

  testWidgets('a failed read leaves a quiet Try again, no stale mark, and '
      'reads again on tap', (tester) async {
    final semantics = tester.ensureSemantics();
    final run = await _start(
      tester,
      setUp: (seerr, _, _) =>
          seerr.similars[603] = const Err(ServerError(statusCode: 500)),
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(find.text('Try again'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Try again to read titles more like this one'),
      findsOneWidget,
    );
    expect(find.text(_heading), findsNothing);
    expect(find.textContaining('Read at'), findsNothing);
    expect(find.byKey(const Key('end'), skipOffstage: false), findsOneWidget);
    final size = tester.getSize(find.widgetWithText(TextButton, 'Try again'));
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size.width, greaterThanOrEqualTo(48));

    run.seerr.similars[603] = pageOf([_like(1, 'Alpha')]);
    await tester.tap(find.text('Try again'));
    await _step(tester);

    expect(find.text('Try again'), findsNothing);
    expect(find.text('Alpha'), findsWidgets);
    expect(run.seerr.count('similar 603'), 2);
    semantics.dispose();
    await _stop(tester, run);
  });

  testWidgets('a read that throws is a failed read, not a crash', (
    tester,
  ) async {
    final run = await _start(
      tester,
      setUp: (seerr, _, _) => seerr.similarThrows = ArgumentError('broken'),
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Try again'), findsOneWidget);
    await _stop(tester, run);
  });

  testWidgets('while reading, the rail shows a loading shelf, not nothing', (
    tester,
  ) async {
    final gate = Completer<void>();
    final run = await _start(
      tester,
      setUp: (seerr, _, _) {
        seerr.gate = gate;
        seerr.similars[603] = pageOf([_like(1, 'Alpha')]);
      },
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(find.text(_heading), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);

    gate.complete();
    await _step(tester);
    expect(find.text('Alpha'), findsWidgets);
    await _stop(tester, run);
  });

  testWidgets('a refresh that fails keeps the rail and says when it was '
      'read', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr, _, _) => seerr.similars[603] = pageOf([_like(1, 'Alpha')]),
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);
    expect(find.text('Alpha'), findsWidgets);

    run.seerr.similars[603] = const Err(ServerError(statusCode: 500));
    await tester.tap(find.byIcon(Icons.refresh));
    await _step(tester);
    await _toEnd(tester);

    expect(find.text('Alpha'), findsWidgets);
    expect(find.textContaining('Read at'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    await _stop(tester, run);
  });

  testWidgets('with third-party artwork off no poster is asked for', (
    tester,
  ) async {
    final run = await _start(
      tester,
      setUp: (seerr, _, _) =>
          seerr.similars[603] = pageOf([_like(1, 'Alpha'), _like(2, 'Beta')]),
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(find.text('Alpha'), findsWidgets);
    expect(run.spy.served, isEmpty);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Image && _fetchesFromNetwork(widget),
        skipOffstage: false,
      ),
      findsNothing,
    );
    await _stop(tester, run);
  });

  testWidgets('with artwork on the posters are asked for', (tester) async {
    final run = await _start(
      tester,
      artwork: true,
      setUp: (seerr, _, _) =>
          seerr.similars[603] = pageOf([_like(1, 'Alpha'), _like(2, 'Beta')]),
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(run.spy.served, isNotEmpty);
    await _stop(tester, run);
  });

  testWidgets('each poster is one stop with its name, state and place', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final run = await _start(
      tester,
      setUp: (seerr, _, _) => seerr.similars[603] = pageOf([
        _like(2, 'Beta', requested: RequestStatus.pending),
        _like(3, 'Gamma'),
      ]),
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(
      find.bySemanticsLabel(RegExp('^Beta, Requested.*1 of 2')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp(r'^Gamma.*2 of 2')), findsOneWidget);
    semantics.dispose();
    await _stop(tester, run);
  });

  testWidgets('each poster shows its year and rating', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr, _, _) => seerr.similars[603] = pageOf([_like(1, 'Alpha')]),
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(_card(tester, 'Alpha').reason, '2020');
    expect(_card(tester, 'Alpha').rating, 7.5);
    await _stop(tester, run);
  });

  testWidgets('keeps twenty titles of a longer list', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr, _, _) => seerr.similars[603] = pageOf([
        for (var id = 1; id <= 25; id++) _like(id, 'Title $id'),
      ]),
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(_card(tester, 'Title 1').count, 20);
    final rail = find.descendant(
      of: find.byType(PosterRail),
      matching: find.byType(Scrollable),
    );
    await tester.drag(rail.first, const Offset(-20000, 0));
    await _step(tester);
    expect(find.text('Title 20'), findsWidgets);
    expect(find.text('Title 21'), findsNothing);
    await _stop(tester, run);
  });

  testWidgets('a held series wears its state, opens its page and is drawn as '
      'a series', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr, library, filmsId) {
        library.items = [show(filmsId, 52, 'Alpha', tmdb: 1)];
        seerr.similars[1399] = pageOf([
          _like(1, 'Alpha', type: DiscoveryMediaType.series),
          _like(2, 'Beta', type: DiscoveryMediaType.series),
        ]);
      },
    );

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);
    await _toEnd(tester);

    expect(_card(tester, 'Alpha').chip?.label, 'Downloaded');
    expect(_card(tester, 'Alpha').kind, MediaKind.series);
    expect(_card(tester, 'Beta').chip, isNull);
    expect(_card(tester, 'Beta').kind, MediaKind.series);

    await tester.tap(find.text('Alpha').first);
    await _step(tester);
    expect(find.text('Library page 52'), findsOneWidget);
    await _stop(tester, run);
  });

  testWidgets('a title of the other kind with the same TMDB id is not the '
      'title itself', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr, _, _) => seerr.similars[1399] = pageOf([
        _like(1399, 'Itself', type: DiscoveryMediaType.series),
        _like(1399, 'Namesake'),
      ]),
    );

    await _open(tester, run, MediaKind.series, 5, tmdb: 1399);
    await _toEnd(tester);

    expect(find.text('Itself'), findsNothing);
    expect(find.text('Namesake'), findsWidgets);
    expect(_card(tester, 'Namesake').kind, MediaKind.movie);
    await _stop(tester, run);
  });

  testWidgets('a movie page does not mistake a held series for a held '
      'movie', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr, library, filmsId) {
        library.items = [show(filmsId, 52, 'Alpha', tmdb: 1)];
        seerr.similars[603] = pageOf([_like(1, 'Alpha')]);
      },
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(_card(tester, 'Alpha').chip, isNull);
    await _stop(tester, run);
  });

  testWidgets('an old successful read says when it was read', (tester) async {
    final base = DateTime(2026, 12, 26, 12);
    var calls = 0;
    final gate = Completer<void>();
    final run = await _start(
      tester,
      clock: () => base.add(Duration(minutes: calls++ == 0 ? 0 : 20)),
      setUp: (seerr, _, _) {
        seerr.similars[603] = pageOf([_like(1, 'Alpha')]);
      },
    );
    run.seerr.gate = gate;

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);
    calls = 0;
    gate.complete();
    await _step(tester);

    expect(find.text('Alpha'), findsWidgets);
    expect(find.textContaining('Read at'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    await _stop(tester, run);
  });

  testWidgets('a fresh successful read carries no stamp', (tester) async {
    final run = await _start(
      tester,
      clock: () => DateTime(2026, 12, 26, 12),
      setUp: (seerr, _, _) => seerr.similars[603] = pageOf([_like(1, 'Alpha')]),
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(find.text('Alpha'), findsWidgets);
    expect(find.textContaining('Read at'), findsNothing);
    await _stop(tester, run);
  });

  testWidgets('reads again when the profile changes', (tester) async {
    final run = await _start(
      tester,
      setUp: (seerr, _, _) => seerr.similars[603] = pageOf([_like(1, 'Alpha')]),
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);
    expect(run.seerr.count('similar 603'), 1);

    await run.app.add(run.seerrModule, 'Second Seerr');
    await _step(tester);
    await _step(tester);

    expect(run.seerr.count('similar 603'), greaterThan(1));
    await _stop(tester, run);
  });

  testWidgets('a slow failed read that ends after a newer one does not mark '
      'it failed', (tester) async {
    final slow = Completer<void>();
    final run = await _start(
      tester,
      setUp: (seerr, _, _) {
        seerr.gate = slow;
        seerr.similars[603] = const Err(ServerError(statusCode: 500));
      },
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);
    run.seerr.gate = null;
    run.seerr.similars[603] = pageOf([_like(2, 'Fresh')]);
    await tester.tap(find.byIcon(Icons.refresh));
    await _step(tester);
    await _toEnd(tester);
    expect(find.text('Fresh'), findsWidgets);

    slow.complete();
    await _step(tester);
    await _toEnd(tester);

    expect(find.text('Fresh'), findsWidgets);
    expect(find.text('Try again'), findsNothing);
    expect(find.textContaining('Read at'), findsNothing);
    await _stop(tester, run);
  });

  testWidgets('a read slow in the library that ends after a newer one does '
      'not replace it', (tester) async {
    final slow = Completer<void>();
    late FakeLibrary shelf;
    final run = await _start(
      tester,
      setUp: (seerr, library, _) {
        shelf = library..gate = slow;
        seerr.similars[603] = pageOf([_like(1, 'Old')]);
      },
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);
    shelf.gate = null;
    run.seerr.similars[603] = pageOf([_like(2, 'Fresh')]);
    await tester.tap(find.byIcon(Icons.refresh));
    await _step(tester);
    await _toEnd(tester);
    expect(find.text('Fresh'), findsWidgets);

    slow.complete();
    await _step(tester);

    expect(find.text('Fresh'), findsWidgets);
    expect(find.text('Old'), findsNothing);
    await _stop(tester, run);
  });

  testWidgets('a slow read that ends after a newer one does not replace it', (
    tester,
  ) async {
    final slow = Completer<void>();
    final run = await _start(
      tester,
      setUp: (seerr, _, _) {
        seerr.gate = slow;
        seerr.similars[603] = pageOf([_like(1, 'Old')]);
      },
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);
    run.seerr.gate = null;
    run.seerr.similars[603] = pageOf([_like(2, 'Fresh')]);
    await tester.tap(find.byIcon(Icons.refresh));
    await _step(tester);
    await _toEnd(tester);
    expect(find.text('Fresh'), findsWidgets);

    slow.complete();
    await _step(tester);

    expect(find.text('Fresh'), findsWidgets);
    expect(find.text('Old'), findsNothing);
    await _stop(tester, run);
  });

  for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
    testWidgets('is accessible at 320 dp, ${scale * 100}% text, in light, '
        'dark and true black', (tester) async {
      final semantics = tester.ensureSemantics();
      final run = await _start(
        tester,
        scale: scale,
        size: const Size(320, 640),
        setUp: (seerr, library, filmsId) {
          library.items = [
            _held(filmsId, 41, 'Alpha with a rather long name indeed', 1),
          ];
          seerr.similars[603] = pageOf([
            _like(
              1,
              'Alpha with a rather long name indeed',
              availability: Availability.available,
            ),
            _like(2, 'Beta', requested: RequestStatus.pending),
            _like(3, 'Gamma and the long road home'),
          ]);
        },
      );

      await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
      await _toEnd(tester);

      expect(tester.takeException(), isNull);
      expect(find.text(_heading), findsOneWidget);
      await expectAccessibleThroughout(tester, scrollable: _scroller);
      semantics.dispose();
      await _stop(tester, run);
    });
  }

  testWidgets('the retry is accessible at 320 dp and 300% text', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final run = await _start(
      tester,
      scale: 3,
      size: const Size(320, 640),
      setUp: (seerr, _, _) =>
          seerr.similars[603] = const Err(ServerError(statusCode: 500)),
    );

    await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
    await _toEnd(tester);

    expect(find.text('Try again'), findsOneWidget);
    await expectAccessibleThroughout(tester, scrollable: _scroller);
    semantics.dispose();
    await _stop(tester, run);
  });

  group('a poster as a Hero', () {
    Finder heroIn(String name) => find.descendant(
      of: find.ancestor(
        of: find.text(name, skipOffstage: false),
        matching: find.byType(PosterCard, skipOffstage: false),
      ),
      matching: find.byType(Hero, skipOffstage: false),
      skipOffstage: false,
    );

    Future<_Run> open(
      WidgetTester tester, {
      bool artwork = true,
      double scale = 1,
    }) async {
      final run = await _start(
        tester,
        artwork: artwork,
        scale: scale,
        setUp: (seerr, library, filmsId) {
          library.items = [_held(filmsId, 41, 'Alpha', 1)];
          seerr.similars[603] = pageOf([
            _like(1, 'Alpha', availability: Availability.available),
            _like(2, 'Beta'),
          ]);
        },
      );
      await _open(tester, run, MediaKind.movie, 7, tmdb: 603);
      await _toEnd(tester);
      return run;
    }

    Future<void> tapBeta(WidgetTester tester) async {
      final card = find
          .ancestor(of: find.text('Beta'), matching: find.byType(PosterCard))
          .first;
      await tester.ensureVisible(card);
      await tester.pump();
      await tester.tap(card, warnIfMissed: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('is a plain poster until it is tapped', (tester) async {
      final run = await open(tester);

      expect(find.byType(Hero), findsNothing);
      await _stop(tester, run);
    });

    testWidgets('a title not held carries the Seerr title tag when tapped', (
      tester,
    ) async {
      final run = await open(tester);

      await tapBeta(tester);

      expect(tester.widget<Hero>(heroIn('Beta')).tag, (
        'title-poster',
        DiscoveryMediaType.movie,
        2,
      ));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      await _stop(tester, run);
    });

    testWidgets('a held title opens its library page and is never a Hero', (
      tester,
    ) async {
      final run = await open(tester);

      await tester.ensureVisible(find.text('Alpha').first);
      await tester.pump();
      await tester.tap(find.text('Alpha').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(heroIn('Alpha'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      await _stop(tester, run);
    });

    testWidgets('is not a Hero with Remove animations on', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final run = await open(tester);

      await tapBeta(tester);

      expect(heroIn('Beta'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      await _stop(tester, run);
    });

    testWidgets('is not a Hero with artwork off', (tester) async {
      final run = await open(tester, artwork: false);

      await tapBeta(tester);

      expect(heroIn('Beta'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      await _stop(tester, run);
    });

    testWidgets('flies without an error at text 3.0', (tester) async {
      final run = await open(tester, scale: 3);

      await tapBeta(tester);

      expect(heroIn('Beta'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _stop(tester, run);
    });
  });
}
