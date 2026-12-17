library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/home/service_page.dart';
import 'package:arr_client/features/statistics/chart_card.dart';
import 'package:arr_client/features/statistics/indexer_statistics_screen.dart';
import 'package:arr_client/features/statistics/statistics_screen.dart';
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

IndexerStat _stat(
  int id,
  String name, {
  int queries = 0,
  int grabs = 0,
  int failedQueries = 0,
  int failedGrabs = 0,
  int average = 0,
}) => IndexerStat(
  id: id,
  name: name,
  queries: queries,
  grabs: grabs,
  failedQueries: failedQueries,
  failedGrabs: failedGrabs,
  averageResponseMs: average,
);

IndexerAppStat _app(String? name, int queries, [int grabs = 0]) =>
    IndexerAppStat(app: name, queries: queries, grabs: grabs);

List<IndexerStat> _seed() => [
  _stat(1, 'Alpha', queries: 20, grabs: 3, failedQueries: 5, average: 300),
  _stat(2, 'Bravo', queries: 10, average: 3000),
  _stat(3, 'Charlie', queries: 0),
];

class _Server implements IndexerStatistics {
  var instanceId = '';
  var stats = <IndexerStat>[];
  var apps = <IndexerAppStat>[];
  ServiceFailure? failure;
  final reads = <({DateTime from, DateTime to})>[];

  @override
  ServiceResult<IndexerReport> indexerReport({
    required DateTime from,
    required DateTime to,
  }) async {
    reads.add((from: from, to: to));
    final failure = this.failure;
    return failure == null
        ? Ok(IndexerReport(indexers: stats, apps: apps))
        : Err(failure);
  }

  @override
  ModuleRoute indexerRoute(int indexerId) => ModuleRoute(
    instanceId: instanceId,
    path: 'prowlarr/search',
    query: {'indexer': '$indexerId'},
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Module extends FakeModule {
  _Module(this.server)
    : super(
        'prowlarr',
        offers: const {CapabilityKind.indexerSearch, CapabilityKind.health},
        category: ModuleCategory.indexers,
      );

  final _Server server;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (IndexerSearchProvider) => server,
      _ => null,
    };
    return found as T?;
  }
}

class _Harness {
  _Harness._(this.app, this.server, this.id, this.router);

  final TestApp app;
  final _Server server;
  final String id;
  final GoRouter router;

  static Future<_Harness> start(
    WidgetTester tester, {
    Size size = const Size(400, 4000),
    bool servicePage = false,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = _Server();
    final module = _Module(server);
    final app = await TestApp.start(tester, modules: [module]);
    final lastId = await app.add(module, 'Finder');
    server.instanceId = lastId;
    final last = app;
    final linked = server;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => servicePage
              ? ServicePage(instanceId: lastId)
              : StatisticsScreen(instanceId: lastId),
        ),
        GoRoute(
          path: '/services/:id/statistics',
          builder: (context, state) =>
              StatisticsScreen(instanceId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/instances/:id/prowlarr/search',
          builder: (context, state) => Text(
            'indexers ${state.pathParameters['id']} '
            '${state.uri.queryParameters['indexer']}',
          ),
        ),
      ],
    );
    return _Harness._(last, linked, lastId, router);
  }

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    bool trueBlack = false,
  }) async {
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

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target, warnIfMissed: false);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a Prowlarr service gets the indexer statistics', (tester) async {
    final harness = await _Harness.start(tester);
    harness.server.stats = _seed();
    await harness.pump(tester);

    expect(find.byType(IndexerStatisticsScreen), findsOneWidget);
    expect(find.text('Statistics'), findsOneWidget);
    expect(find.text('Finder'), findsOneWidget);
    expect(harness.server.reads, hasLength(1));
    await harness.stop(tester);
  });

  testWidgets('asks for the chosen period as start and end of day', (
    tester,
  ) async {
    final harness = await _Harness.start(tester);
    harness.server.stats = _seed();
    await harness.pump(tester);

    final month = harness.server.reads.single;
    expect(month.from, DateTime(2026, 10, 27));
    expect(month.to, DateTime(2026, 11, 27));

    await _tap(tester, find.text('7 days'));
    expect(harness.server.reads.last.from, DateTime(2026, 11, 19));
    expect(harness.server.reads.last.to, DateTime(2026, 11, 27));
    await _tap(tester, find.text('90 days'));
    expect(harness.server.reads.last.from, DateTime(2026, 8, 28));
    expect(harness.server.reads, hasLength(3));
    await harness.stop(tester);
  });

  testWidgets('shows the totals of every indexer as sentences', (tester) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(tester);
    harness.server.stats = _seed();
    await harness.pump(tester);

    expect(
      find.bySemanticsLabel('Queries: 30, Sent to 2 indexers'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Grabs: 3, Releases sent to a download client'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Failures: 5, 15% of everything tried'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Average response: 1.2 s, Over the queries and feed checks Prowlarr timed',
      ),
      findsOneWidget,
    );
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('points at the failing and the slow indexer in words', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(tester);
    harness.server.stats = _seed();
    await harness.pump(tester);

    expect(
      find.bySemanticsLabel(
        'Most failures: Alpha, Failing often: 21% failed, 5 of 23',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Slowest: Bravo, Slow: answers in 3 s on average'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Most grabbed from: Alpha, 3 grabs'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.hourglass_bottom), findsOneWidget);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('does not call a quiet indexer slow or failing', (tester) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(tester);
    harness.server.stats = [
      _stat(1, 'Alpha', queries: 99, failedQueries: 1, average: 400),
    ];
    await harness.pump(tester);

    expect(
      find.bySemanticsLabel(
        'Most failures: Alpha, Some failures: 1% failed, 1 of 99',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Slowest: Alpha, Answers in 400 ms on average'),
      findsOneWidget,
    );
    expect(find.textContaining('Failing often: 1%'), findsNothing);
    expect(find.textContaining('Slow: 400'), findsNothing);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('draws the three charts with words and numbers', (tester) async {
    final harness = await _Harness.start(tester);
    harness.server.stats = _seed();
    await harness.pump(tester);

    expect(find.text('Queries and grabs by indexer'), findsOneWidget);
    expect(find.text('20 queries, 3 grabs'), findsOneWidget);
    expect(find.text('10 queries, 0 grabs'), findsOneWidget);
    expect(find.text('Failure rate by indexer'), findsOneWidget);
    expect(find.text('Failing often: 21% failed (5 of 23)'), findsOneWidget);
    expect(find.text('Average response time'), findsOneWidget);
    expect(find.text('Slow: 3 s'), findsOneWidget);
    expect(find.text('300 ms'), findsOneWidget);
    expect(find.text('Charlie'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('draws a chart by app with queries and grabs in words', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(tester, size: const Size(400, 6000));
    harness.server.stats = _seed();
    harness.server.apps = [
      _app('Sonarr', 40, 6),
      _app('Sonarr', 2),
      _app('Radarr', 12, 1),
      _app('Lidarr', 1),
    ];
    await harness.pump(tester);

    expect(find.text('Queries and grabs by app'), findsOneWidget);
    expect(find.text('42 queries, 6 grabs'), findsOneWidget);
    expect(find.text('12 queries, 1 grab'), findsOneWidget);
    expect(find.text('1 query, 0 grabs'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Sonarr.*42 queries, 6 grabs')),
      findsWidgets,
    );
    final sonarr = tester.getTopLeft(find.text('Sonarr').first).dy;
    final radarr = tester.getTopLeft(find.text('Radarr').first).dy;
    final lidarr = tester.getTopLeft(find.text('Lidarr').first).dy;
    expect(sonarr, lessThan(radarr));
    expect(radarr, lessThan(lidarr));
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the chart by app has a table of the same numbers', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 6000));
    harness.server.stats = _seed();
    harness.server.apps = [_app('Sonarr', 40, 6), _app('Radarr', 12, 1)];
    await harness.pump(tester);

    final card = find.ancestor(
      of: find.text('Queries and grabs by app'),
      matching: find.byType(ChartCard),
    );
    final toggle = find.descendant(
      of: card,
      matching: find.text('Show as table'),
    );
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.descendant(
          of: card,
          matching: find.byKey(const ValueKey('table-header')),
        ),
        matching: find.text('App'),
      ),
      findsOneWidget,
    );
    expect(find.descendant(of: card, matching: find.text('40')), findsWidgets);
    expect(find.descendant(of: card, matching: find.text('6')), findsWidgets);
    await harness.stop(tester);
  });

  testWidgets('shows the ten biggest apps in the chart, all in the table', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 9000));
    harness.server.stats = _seed();
    harness.server.apps = [
      for (var i = 1; i <= 12; i++) _app('App $i', i * 10),
    ];
    await harness.pump(tester);

    expect(find.text('Queries and grabs by app'), findsOneWidget);
    expect(find.text('120 queries, 0 grabs'), findsOneWidget);
    expect(find.text('30 queries, 0 grabs'), findsOneWidget);
    expect(find.text('20 queries, 0 grabs'), findsNothing);
    expect(find.text('10 queries, 0 grabs'), findsNWidgets(1));
    await harness.stop(tester);
  });

  testWidgets('names an unknown app and wraps a long name', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(320, 4000));
    harness.server.stats = _seed();
    harness.server.apps = [
      _app(null, 5),
      _app('A very long application name that has to wrap over lines', 9),
    ];
    await harness.pump(tester, textScale: 3);

    expect(find.text('Unknown app'), findsOneWidget);
    expectTextFits(find.textContaining('very long application'));
    expect(tester.takeException(), isNull);
    await harness.stop(tester);
  });

  for (final trueBlack in [false, true]) {
    testWidgets(
      'the chart by app is really dark${trueBlack ? ', true black' : ''}',
      (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final harness = await _Harness.start(
          tester,
          size: const Size(400, 6000),
        );
        harness.server.stats = _seed();
        harness.server.apps = [_app('Sonarr', 40, 6)];
        await harness.pump(tester, trueBlack: trueBlack);

        final theme = Theme.of(
          tester.element(find.text('Queries and grabs by app')),
        );
        expect(theme.brightness, Brightness.dark);
        expect(
          theme.scaffoldBackgroundColor.computeLuminance(),
          lessThan(0.05),
        );
        if (trueBlack) {
          expect(theme.scaffoldBackgroundColor, const Color(0xFF000000));
        }
        await harness.stop(tester);
      },
    );
  }

  testWidgets('shows an agent that is not a plain name as Unknown app', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(tester, size: const Size(400, 6000));
    harness.server.stats = _seed();
    harness.server.apps = [
      _app(indexerAppName('Sonarr (apikey=abcdef)'), 5),
      _app(indexerAppName('passkey=0123456789abcdef0123456789abcdef'), 4),
      _app(indexerAppName('me@example.com'), 3),
      _app(indexerAppName('192.168.1.5'), 2),
      _app(indexerAppName('Radarr/5.0 apikey=0123456789abcdef'), 1),
    ];
    await harness.pump(tester);

    expect(find.text('Unknown app'), findsWidgets);
    expect(find.text('Radarr'), findsWidgets);
    expect(find.textContaining('apikey'), findsNothing);
    expect(find.textContaining('passkey'), findsNothing);
    expect(find.textContaining('example.com'), findsNothing);
    expect(find.textContaining('192.168'), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp('apikey|passkey|example|192')),
      findsNothing,
    );
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('says so when no app asked in the period', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 6000));
    harness.server.stats = _seed();
    harness.server.apps = [_app('Idle', 0), _app('Idle', 0)];
    await harness.pump(tester);

    expect(find.text('No app asked in this period.'), findsOneWidget);
    expect(find.text('Queries and grabs by app'), findsNothing);
    expect(find.text('Idle'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('says so when there is no data at all, apps included', (
    tester,
  ) async {
    final harness = await _Harness.start(tester);
    harness.server.stats = [_stat(3, 'Charlie')];
    await harness.pump(tester);

    expect(find.text('No app asked in this period.'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('says so when nothing failed', (tester) async {
    final harness = await _Harness.start(tester);
    harness.server.stats = [_stat(1, 'Alpha', queries: 4, average: 100)];
    await harness.pump(tester);

    expect(find.text('No query or grab failed in this period.'), findsOne);
    expect(find.text('Failure rate by indexer'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('every chart has a table of the same numbers', (tester) async {
    final harness = await _Harness.start(tester);
    harness.server.stats = _seed();
    await harness.pump(tester);

    final toggle = find.text('Show as table').first;
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    expect(
      tester
          .getSize(find.widgetWithText(TextButton, 'Show as table').first)
          .height,
      greaterThanOrEqualTo(48),
    );
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('table-header')),
        matching: find.text('Grabs'),
      ),
      findsOneWidget,
    );
    expect(find.text('Show as chart'), findsOneWidget);
    expect(find.text('Show as table'), findsNWidgets(2));
    await harness.stop(tester);
  });

  testWidgets('shows only the ten biggest in a chart and says so', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 9000));
    harness.server.stats = [
      for (var id = 1; id <= 12; id++)
        _stat(id, 'Index $id', queries: id * 10, average: id),
    ];
    await harness.pump(tester);

    expect(
      find.textContaining('The 10 biggest; the table lists them all.'),
      findsNWidgets(2),
    );
    expect(find.text('Index 12'), findsAtLeast(2));
    expect(find.text('Index 3'), findsAtLeast(2));
    expect(find.text('Index 2'), findsNothing);
    expect(find.text('Index 1'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('each figure opens the indexers list with that indexer', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(tester);
    harness.server.stats = _seed();
    await harness.pump(tester);

    final cases = <String, String>{
      'Open Alpha in the indexers list': '1',
      'Open Bravo in the indexers list': '2',
    };
    for (final MapEntry(key: label, value: id) in cases.entries) {
      await _tap(tester, find.bySemanticsLabel(label).first);
      expect(find.text('indexers ${harness.id} $id'), findsOneWidget);
      harness.router.go('/');
      await tester.pumpAndSettle();
    }
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('says when there is no data for the period', (tester) async {
    final harness = await _Harness.start(tester);
    harness.server.stats = [_stat(3, 'Charlie')];
    await harness.pump(tester);

    expect(find.textContaining('has no statistics for this period'), findsOne);
    expect(find.text('Queries and grabs by indexer'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('says a failed read and reads again on retry', (tester) async {
    final harness = await _Harness.start(tester);
    harness.server.failure = const Unreachable();
    await harness.pump(tester);

    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Queries and grabs by indexer'), findsNothing);
    harness.server
      ..failure = null
      ..stats = _seed();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Queries and grabs by indexer'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('keeps the last data with its age when a refresh fails', (
    tester,
  ) async {
    final harness = await _Harness.start(tester);
    harness.server.stats = _seed();
    await harness.pump(tester);
    expect(find.text('Queries and grabs by indexer'), findsOneWidget);

    harness.server.failure = const Unreachable();
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.text('Queries and grabs by indexer'), findsOneWidget);
    expect(find.text('20 queries, 3 grabs'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.textContaining('Saved data from'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('says when an indexer is called failing or slow', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 6000));
    harness.server.stats = _seed();
    await harness.pump(tester);

    expect(
      find.text(
        'Failing often: 10% or more of the queries and grabs failed. '
        'Slow: an average response of 2 s or more.',
      ),
      findsNWidgets(3),
    );
    await harness.stop(tester);
  });

  testWidgets('keeps long indexer names inside their rows', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(320, 640));
    harness.server.stats = [
      _stat(
        1,
        'Long Named Private Tracker Indexer',
        queries: 30,
        failedQueries: 20,
        average: 4000,
      ),
    ];
    await harness.pump(tester, textScale: 3);

    expectTextFits(find.textContaining('Private Tracker'));
    expect(tester.takeException(), isNull);
    await harness.stop(tester);
  });

  for (final (width, scale) in [(320.0, 3.0), (400.0, 2.0), (400.0, 1.0)]) {
    for (final trueBlack in [false, true]) {
      testWidgets('is accessible at ${width.round()} dp and '
          '${(scale * 100).round()}% text'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await _Harness.start(
          tester,
          size: Size(width, width == 400 && scale == 1 ? 4000 : 640),
        );
        harness.server.stats = _seed();
        harness.server.apps = [
          _app('Sonarr', 40, 6),
          _app('Radarr', 12, 1),
          _app('A very long application name that has to wrap', 3),
        ];
        await harness.pump(tester, textScale: scale, trueBlack: trueBlack);

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, pages: 200);
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  }

  testWidgets('the service page has a Statistics shortcut that opens it', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, servicePage: true);
    harness.server.stats = _seed();
    await harness.pump(tester);

    final shortcut = find.widgetWithText(ListTile, 'Statistics');
    await tester.scrollUntilVisible(
      shortcut,
      200,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(shortcut);
    await tester.pumpAndSettle();

    expect(find.text('Queries and grabs by indexer'), findsOneWidget);
    await harness.stop(tester);
  });
}
