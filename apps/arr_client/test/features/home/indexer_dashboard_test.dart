library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/home/service_page.dart';
import 'package:arr_client/features/home/service_tiles.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';
import '../../text_fits.dart';

final _noon = DateTime(2026, 11, 26, 12);

Indexer _indexer(int id, String name, {bool enabled = true, DateTime? until}) =>
    Indexer(
      id: id,
      name: name,
      protocol: DownloadProtocol.torrent,
      enabled: enabled,
      failureUntil: until,
    );

IndexerStat _stat(int id, {int queries = 0, int grabs = 0, int failed = 0}) =>
    IndexerStat(
      id: id,
      name: 'Indexer $id',
      queries: queries,
      grabs: grabs,
      failedQueries: failed,
      failedGrabs: 0,
      averageResponseMs: 100,
    );

class _Server implements IndexerStatistics {
  var indexerList = <Indexer>[];
  var stats = <IndexerStat>[];
  ServiceFailure? indexerFailure;
  ServiceFailure? statsFailure;
  var indexerReads = 0;
  var statsReads = 0;
  final windows = <({DateTime from, DateTime to})>[];

  @override
  ServiceResult<List<Indexer>> indexers() async {
    indexerReads++;
    final failure = indexerFailure;
    return failure == null ? Ok(indexerList) : Err(failure);
  }

  @override
  ServiceResult<List<IndexerStat>> indexerStatistics({
    required DateTime from,
    required DateTime to,
  }) async {
    statsReads++;
    windows.add((from: from, to: to));
    final failure = statsFailure;
    return failure == null ? Ok(stats) : Err(failure);
  }

  @override
  ModuleRoute indexerRoute(int indexerId) =>
      ModuleRoute(instanceId: '', path: 'prowlarr/search');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Health implements HealthProvider {
  @override
  ServiceResult<List<HealthIssue>> health() async => const Ok([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Module extends FakeModule {
  _Module(this.server, this.health)
    : super(
        'prowlarr',
        offers: const {CapabilityKind.indexerSearch, CapabilityKind.health},
        category: ModuleCategory.indexers,
      );

  final _Server server;
  final _Health health;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (IndexerSearchProvider) => server,
      const (HealthProvider) => health,
      _ => null,
    };
    return found as T?;
  }
}

class _Harness {
  _Harness._(this.app, this.server, this.id, this.tiles);

  final TestApp app;
  final _Server server;
  final String id;
  final bool tiles;

  static Future<_Harness> start(
    WidgetTester tester, {
    required Size size,
    bool tiles = false,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = _Server();
    final module = _Module(server, _Health());
    final app = await TestApp.start(tester, modules: [module]);
    final id = await app.add(module, 'Finder');
    return _Harness._(app, server, id, tiles);
  }

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    bool trueBlack = false,
  }) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => tiles
              ? Scaffold(
                  body: Consumer(
                    builder: (context, ref, _) => ServiceTiles(
                      instances: [
                        for (final active
                            in ref.watch(scopeProvider)?.instances ??
                                const <ActiveInstance>[])
                          active.instance,
                      ],
                    ),
                  ),
                )
              : ServicePage(instanceId: id),
        ),
        GoRoute(
          path: '/service/:id',
          builder: (context, state) => ServicePage(instanceId: id),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(app.services),
          clockProvider.overrideWithValue(() => _noon),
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
    await tester.pumpAndSettle();
  }

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}

void _seed(_Server server) {
  server
    ..indexerList = [
      _indexer(1, 'One'),
      _indexer(2, 'Two'),
      _indexer(3, 'Three', enabled: false),
      _indexer(4, 'Four', until: DateTime(2026, 11, 26, 14)),
      _indexer(5, 'Five', until: DateTime(2026, 11, 26, 9)),
      _indexer(6, 'Six', until: DateTime(2026, 11, 27)),
    ]
    ..stats = [
      _stat(1, queries: 30, grabs: 2, failed: 4),
      _stat(2, queries: 6, grabs: 1),
    ];
}

void main() {
  testWidgets(
    'the page counts indexers on, paused and off, and the last 24 hours',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final harness = await _Harness.start(tester, size: const Size(400, 2400));
      _seed(harness.server);
      await harness.pump(tester);

      expect(find.text('Indexers'), findsOneWidget);
      expect(find.text('The last 24 hours'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^3\s+Turned on')), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'^2\s+Paused after failures')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp(r'^1\s+Turned off')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^36\s+Queries')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^3\s+Grabs')), findsOneWidget);
      expect(find.byIcon(Icons.pause_circle_outline), findsOneWidget);
      expect(find.byIcon(Icons.power_settings_new), findsOneWidget);
      semantics.dispose();
      await harness.stop(tester);
    },
  );

  testWidgets('opening the page reads only the indexers and their figures', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    _seed(harness.server);
    await harness.pump(tester);

    expect(harness.server.indexerReads, 1);
    expect(harness.server.statsReads, 1);
    await harness.stop(tester);
  });

  testWidgets('asks for a rolling 24 hours ending now, once per read', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    _seed(harness.server);
    await harness.pump(tester);

    expect(harness.server.windows, [
      (from: DateTime(2026, 11, 25, 12), to: _noon),
    ]);
    expect(
      harness.server.windows.single.to.difference(
        harness.server.windows.single.from,
      ),
      const Duration(hours: 24),
    );
    await harness.stop(tester);
  });

  testWidgets('shows no count that could not be read', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    _seed(harness.server);
    harness.server
      ..indexerFailure = const Unreachable()
      ..statsFailure = const Unreachable();
    await harness.pump(tester);

    expect(find.text('Turned on'), findsNothing);
    expect(find.text('Queries'), findsNothing);
    expect(find.text('Retry'), findsNWidgets(2));
    await harness.stop(tester);
  });

  testWidgets('keeps the last counts with their age when a read fails', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    _seed(harness.server);
    await harness.pump(tester);
    harness.server.indexerFailure = const Unreachable();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
    await tester.pumpAndSettle();

    expect(find.text('Turned on'), findsOneWidget);
    expect(find.textContaining('Saved data from'), findsWidgets);
    await harness.stop(tester);
  });

  testWidgets('the Home tile shows the same counts in words with icons', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1200),
      tiles: true,
    );
    _seed(harness.server);
    await harness.pump(tester);

    expect(find.text('3 on'), findsOneWidget);
    expect(find.text('2 paused'), findsOneWidget);
    expect(find.text('1 off'), findsOneWidget);
    expect(find.text('36 queries in the last 24 hours'), findsOneWidget);
    expect(find.text('3 grabs in the last 24 hours'), findsOneWidget);
    expect(find.byIcon(Icons.pause_circle_outline), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^prowlarr, Finder, Connected, 3 on, 2 paused, 1 off, '
          r'36 queries in the last 24 hours, 3 grabs in the last 24 hours$',
        ),
      ),
      findsOneWidget,
    );
    expect(harness.server.indexerReads, 1);
    expect(harness.server.statsReads, 1);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the Home tile shows no count that could not be read', (
    tester,
  ) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1200),
      tiles: true,
    );
    _seed(harness.server);
    harness.server
      ..indexerFailure = const Unreachable()
      ..statsFailure = const Unreachable();
    await harness.pump(tester);

    expect(find.textContaining(' on'), findsNothing);
    expect(find.textContaining('queries'), findsNothing);
    expect(find.text('Problem'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('wraps long text on a small phone at 300% text', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(320, 2400));
    _seed(harness.server);
    await harness.pump(tester, textScale: 3);

    expectTextFits(find.text('Paused after failures'));
    expectTextFits(find.text('Queries'));
    expect(tester.takeException(), isNull);
    await harness.stop(tester);
  });

  for (final tiles in [false, true]) {
    for (final trueBlack in [false, true]) {
      testWidgets('is accessible at 320 dp and 300% text, '
          '${tiles ? 'Home tile' : 'service page'}'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await _Harness.start(
          tester,
          size: const Size(320, 640),
          tiles: tiles,
        );
        _seed(harness.server);
        await harness.pump(tester, textScale: 3, trueBlack: trueBlack);

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, pages: 200);
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  }
}
