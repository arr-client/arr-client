library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/home/dashboard/client_board_data.dart';
import 'package:arr_client/features/home/dashboard/speed_graph.dart';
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

const _busy = ClientSummary(
  downloading: 2,
  completed: 5,
  stalled: 1,
  paused: 3,
  errored: 1,
  total: 12,
  downSpeed: 1572864,
  upSpeed: 262144,
  downLimit: 2097152,
  upLimit: 524288,
  connection: ClientConnection.connected,
  freeSpace: 549755813888,
  allTimeDownloaded: 10737418240,
  allTimeUploaded: 21474836480,
  ratio: 2,
);

class _Server implements TorrentClientOverview {
  var summaryValue = _busy;
  ServiceFailure? failure;
  var reads = 0;
  Completer<void>? hold;
  var running = 0;
  var widest = 0;

  @override
  ServiceResult<ClientSummary> summary() async {
    reads++;
    running++;
    if (running > widest) widest = running;
    final gate = hold;
    if (gate != null) await gate.future;
    running--;
    final failed = failure;
    return failed == null ? Ok(summaryValue) : Err(failed);
  }

  @override
  ModuleRoute get torrentsRoute =>
      const ModuleRoute(instanceId: 'i', path: 'qbittorrent/torrents');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Health implements HealthProvider {
  var issues = <HealthIssue>[];

  @override
  bool get providesDiskSpace => false;

  @override
  ServiceResult<List<HealthIssue>> health() async => Ok(issues);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Module extends FakeModule {
  _Module(this.server, this.health)
    : super(
        'qbittorrent',
        offers: const {CapabilityKind.downloadProgress, CapabilityKind.health},
        category: ModuleCategory.downloadClient,
      );

  final _Server server;
  final _Health health;
  final others = <String, _Server>{};

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DownloadProgressProvider) =>
        others[context.instance.name] ?? server,
      const (HealthProvider) => health,
      _ => null,
    };
    return found as T?;
  }
}

class _Harness {
  _Harness._(
    this.app,
    this.server,
    this.health,
    this.id,
    this.tiles,
    this.module,
  );

  final _Module module;
  var now = _noon;

  final TestApp app;
  final _Server server;
  final _Health health;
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
    final health = _Health();
    final module = _Module(server, health);
    final app = await TestApp.start(tester, modules: [module]);
    final id = await app.add(module, 'Seedbox');
    return _Harness._(app, server, health, id, tiles, module);
  }

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    bool trueBlack = false,
    ThemeMode mode = ThemeMode.system,
    void Function(String location)? onOpen,
    String? pageId,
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
              : ServicePage(instanceId: pageId ?? id),
        ),
        GoRoute(
          path: '/instances/:id/:path(.*)',
          builder: (context, state) {
            onOpen?.call(state.uri.toString());
            return ServicePage(instanceId: id);
          },
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(app.services),
          clockProvider.overrideWithValue(() => now),
        ],
        retry: (_, _) => null,
        child: MaterialApp.router(
          routerConfig: router,
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          themeMode: mode,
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

ClientSummary _with({
  ClientConnection connection = ClientConnection.connected,
  int? freeSpace = 549755813888,
  int total = 12,
  int downloading = 2,
  int completed = 5,
  int stalled = 0,
  int paused = 0,
  int errored = 0,
  int? downLimit,
  int? upLimit,
  double? ratio,
}) => ClientSummary(
  downloading: downloading,
  completed: completed,
  stalled: stalled,
  paused: paused,
  errored: errored,
  total: total,
  downSpeed: 0,
  upSpeed: 0,
  downLimit: downLimit,
  upLimit: upLimit,
  connection: connection,
  freeSpace: freeSpace,
  ratio: ratio,
);

ClientSummary _speeds(int down, int up) => ClientSummary(
  downloading: 2,
  completed: 5,
  stalled: 0,
  paused: 0,
  errored: 0,
  total: 7,
  downSpeed: down,
  upSpeed: up,
  connection: ClientConnection.connected,
);

Future<void> _read(
  WidgetTester tester,
  _Harness harness, {
  int seconds = 5,
}) async {
  harness.now = harness.now.add(Duration(seconds: seconds));
  await _pull(tester);
}

Future<void> _pull(WidgetTester tester) async {
  await tester.dragFrom(const Offset(200, 120), const Offset(0, 400));
  await tester.pumpAndSettle();
}

SpeedPainter _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byKey(const ValueKey('client-speed-chart')),
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is CustomPaint && widget.painter is SpeedPainter,
                ),
              ),
            )
            .painter!
        as SpeedPainter;

void main() {
  testWidgets('the page counts the torrents by state, in words and icons', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);

    expect(find.text('Torrents'), findsWidgets);
    for (final (label, count) in [
      ('Downloading', 2),
      ('Completed or seeding', 5),
      ('Stalled', 1),
      ('Paused or stopped', 3),
      ('With an error', 1),
    ]) {
      expect(
        find.bySemanticsLabel(RegExp('^$count\\s+$label')),
        findsOneWidget,
        reason: label,
      );
    }
    expect(find.byIcon(Icons.downloading), findsWidgets);
    expect(find.byIcon(Icons.check_circle), findsWidgets);
    expect(find.byIcon(Icons.hourglass_empty), findsOneWidget);
    expect(find.byIcon(Icons.pause_circle_outline), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsWidgets);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the page says speeds, limits as numbers, space and totals', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);

    expect(find.text('Downloading at 1.5 MiB/s'), findsOneWidget);
    expect(find.text('Uploading at 256.0 KiB/s'), findsOneWidget);
    expect(find.text('Limit 2.0 MiB/s'), findsOneWidget);
    expect(find.text('Limit 512.0 KiB/s'), findsOneWidget);
    expect(find.text('512.0 GiB free on disk'), findsOneWidget);
    expect(
      find.text('All time: 10.0 GiB downloaded, 20.0 GiB uploaded'),
      findsOneWidget,
    );
    expect(find.text('Share ratio 2.00'), findsOneWidget);
    expect(find.text('Connected to the network'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
    expect(find.byType(Slider), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('leaves out the limits, totals and ratio it was not told', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.summaryValue = _with(freeSpace: null);
    await harness.pump(tester);

    expect(find.textContaining('Limit'), findsNothing);
    expect(find.textContaining('All time'), findsNothing);
    expect(find.textContaining('Share ratio'), findsNothing);
    expect(find.textContaining('free on disk'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('a firewalled connection is a warning in words and an icon', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.summaryValue = _with(
      connection: ClientConnection.firewalled,
    );
    await harness.pump(tester);

    expect(
      find.text('Firewalled: incoming connections may be blocked'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.shield_outlined), findsOneWidget);
    expect(find.text('Connected to the network'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('a disconnected client is a warning in words and an icon', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.summaryValue = _with(
      connection: ClientConnection.disconnected,
    );
    await harness.pump(tester);

    expect(
      find.text('Disconnected: qBittorrent has no network connection'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.link_off), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('an unknown connection says nothing about the connection', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.summaryValue = _with(connection: ClientConnection.unknown);
    await harness.pump(tester);

    expect(find.text('Connected to the network'), findsNothing);
    expect(find.textContaining('Firewalled'), findsNothing);
    expect(find.textContaining('Disconnected'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('low disk space is a warning in words and an icon', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.summaryValue = _with(freeSpace: 2147483648);
    await harness.pump(tester);

    expect(find.text('Low disk space: 2.0 GiB free'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_outlined), findsOneWidget);
    final box = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byKey(const ValueKey('client-space')),
        matching: find.byType(DecoratedBox),
      ),
    );
    final colors = ItemStateColors.ofContext(
      tester.element(find.byKey(const ValueKey('client-space'))),
    );
    expect(
      (box.decoration as BoxDecoration).color,
      colors.needsAttention.container,
    );
    await harness.stop(tester);
  });

  testWidgets('an empty client says so and still shows its state', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.summaryValue = _with(
      total: 0,
      downloading: 0,
      completed: 0,
      ratio: 1.5,
    );
    await harness.pump(tester);

    expect(find.text('qBittorrent has no torrents.'), findsOneWidget);
    expect(find.text('Completed or seeding'), findsNothing);
    expect(find.text('Connected to the network'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('opening the page reads the summary once', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);

    expect(harness.server.reads, 1);
    await harness.stop(tester);
  });

  testWidgets('shows no count that could not be read, and offers a retry', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.failure = const Unreachable();
    await harness.pump(tester);

    expect(find.text('Completed or seeding'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('keeps the last counts with their age when a read fails', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);
    harness.server.failure = const Unreachable();
    await _pull(tester);

    expect(find.text('Completed or seeding'), findsOneWidget);
    expect(find.textContaining('Saved data from'), findsWidgets);
    await harness.stop(tester);
  });

  testWidgets('shows what qBittorrent health says through the Home sentences', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.health.issues = const [
      HealthIssue(
        source: 'qBittorrent',
        level: HealthLevel.warning,
        message: 'TorrentClientFirewalledMessage',
      ),
      HealthIssue(
        source: 'qBittorrent',
        level: HealthLevel.warning,
        message: 'TorrentClientDiskSpaceLowMessage',
      ),
      HealthIssue(
        source: 'qBittorrent',
        level: HealthLevel.warning,
        message: 'TorrentClientDisconnectedMessage',
      ),
    ];
    await harness.pump(tester);

    expect(
      find.textContaining('reports that it is firewalled'),
      findsOneWidget,
    );
    expect(find.textContaining('reports low free disk space'), findsOneWidget);
    expect(
      find.textContaining('reports that it is disconnected'),
      findsOneWidget,
    );
    await harness.stop(tester);
  });

  testWidgets('the Torrents shortcut opens the torrent board', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    final opened = <String>[];
    await harness.pump(tester, onOpen: opened.add);

    await tester.ensureVisible(find.byKey(const ValueKey('Torrents')));
    await tester.tap(find.byKey(const ValueKey('Torrents')));
    await tester.pumpAndSettle();

    expect(opened.last, '/instances/i/qbittorrent/torrents');
    await harness.stop(tester);
  });

  testWidgets('the page offers no way to change qBittorrent', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);

    expect(find.byType(Switch), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.text('Pause'), findsNothing);
    expect(find.textContaining('Resume'), findsNothing);
    expect(find.textContaining('Remove'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('the Home tile shows speeds and counts in words with icons', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1200),
      tiles: true,
    );
    await harness.pump(tester);

    expect(find.text('2 downloading'), findsOneWidget);
    expect(find.text('5 completed'), findsOneWidget);
    expect(find.text('1 stalled'), findsOneWidget);
    expect(find.text('3 paused or stopped'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ServiceTile),
        matching: find.text('1 torrent with an error'),
      ),
      findsOneWidget,
    );
    expect(find.text('Download 1.5 MiB/s'), findsOneWidget);
    expect(find.text('Upload 256.0 KiB/s'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
    expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^qbittorrent, Seedbox, Connected, 2 downloading, 5 completed, '
          r'1 stalled, 3 paused or stopped, 1 torrent with an error, '
          r'Download 1\.5 MiB/s, Upload 256\.0 KiB/s$',
        ),
      ),
      findsOneWidget,
    );
    expect(harness.server.reads, 1);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the Home tile leaves out the states with nothing in them', (
    tester,
  ) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1200),
      tiles: true,
    );
    harness.server.summaryValue = _with();
    await harness.pump(tester);

    expect(find.text('2 downloading'), findsOneWidget);
    expect(find.textContaining('stalled'), findsNothing);
    expect(find.textContaining('paused or stopped'), findsNothing);
    expect(find.textContaining('with an error'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('the Home tile turns amber for a connection warning', (
    tester,
  ) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1200),
      tiles: true,
    );
    harness.health.issues = const [
      HealthIssue(
        source: 'qBittorrent',
        level: HealthLevel.warning,
        message: 'TorrentClientFirewalledMessage',
      ),
    ];
    await harness.pump(tester);

    expect(find.text('Warning'), findsOneWidget);
    expect(find.text('1 problem'), findsOneWidget);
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
    harness.server.failure = const Unreachable();
    await harness.pump(tester);

    expect(find.textContaining('downloading'), findsNothing);
    expect(find.textContaining('Download '), findsNothing);
    expect(find.text('Problem'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('says it collects readings until two exist, with no axes', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);

    expect(find.textContaining('Collecting speed readings'), findsOneWidget);
    expect(find.byKey(const ValueKey('client-speed-chart')), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('draws download and upload from the readings with words', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.summaryValue = _speeds(1048576, 262144);
    await harness.pump(tester);
    harness.server.summaryValue = _speeds(3145728, 524288);
    await _read(tester, harness);
    harness.server.summaryValue = _speeds(2097152, 131072);
    await _read(tester, harness);

    expect(find.byKey(const ValueKey('client-speed-chart')), findsOneWidget);
    expect(find.text('Speed over the last minutes'), findsOneWidget);
    expect(
      find.text(
        'Download speed over the last minute, now 2.0 MiB/s, highest 3.0 MiB/s'
        '\nUpload speed over the last minute, now 128.0 KiB/s, '
        'highest 512.0 KiB/s',
      ),
      findsOneWidget,
    );
    expect(find.text('Scale from 0 to 3.0 MiB/s'), findsOneWidget);
    expect(find.text('Download, solid line'), findsOneWidget);
    expect(find.text('Upload, dashed line'), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
    expect(find.text('1 minute ago'), findsOneWidget);
    final painter = _painter(tester);
    final colors = ItemStateColors.ofContext(
      tester.element(find.byKey(const ValueKey('client-speed-chart'))),
    );
    expect(painter.down, colors.downloading.accent);
    expect(painter.up, colors.downloaded.accent);
    expect(
      [for (final s in painter.samples) s.down],
      [1048576, 3145728, 2097152],
    );
    expect([for (final s in painter.samples) s.up], [262144, 524288, 131072]);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('client-speed-legend-down')),
        matching: find.byIcon(Icons.arrow_downward),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('client-speed-legend-up')),
        matching: find.byIcon(Icons.arrow_upward),
      ),
      findsOneWidget,
    );
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the graph makes no extra read and no write', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);
    await _read(tester, harness);
    await _read(tester, harness);

    expect(harness.server.reads, 3);
    await harness.stop(tester);
  });

  testWidgets('shows the table of the graph in the same words', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.summaryValue = _speeds(1048576, 262144);
    await harness.pump(tester);
    harness.server.summaryValue = _speeds(3145728, 524288);
    await _read(tester, harness);
    await tester.ensureVisible(find.text('Show as table'));
    await tester.tap(find.text('Show as table'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('client-speed-chart')), findsNothing);
    expect(find.text('Highest'), findsOneWidget);
    expect(find.text('3.0 MiB/s'), findsWidgets);
    expect(find.text('512.0 KiB/s'), findsWidgets);
    await harness.stop(tester);
  });

  testWidgets('a failed read is a gap in the lines, not a zero', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.summaryValue = _speeds(1048576, 262144);
    await harness.pump(tester);
    harness.server.summaryValue = _speeds(2097152, 262144);
    await _read(tester, harness);
    harness.server.failure = const Unreachable();
    await _read(tester, harness);

    expect(
      find.textContaining('could not be read at the last try'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('client-speed-chart')), findsOneWidget);
    expect(
      [for (final s in _painter(tester).samples) s.isGap],
      [false, false, true],
    );
    expect(find.textContaining('last reading 2.0 MiB/s'), findsNWidgets(1));
    expect(find.textContaining('now 2.0 MiB/s'), findsNothing);
    expect(find.text('Last reading'), findsOneWidget);
    expect(find.text('Now'), findsNothing);

    harness.server.failure = null;
    harness.server.summaryValue = _speeds(524288, 0);
    await _read(tester, harness);

    expect(
      find.textContaining('could not be read at the last try'),
      findsNothing,
    );
    expect(
      [for (final s in _painter(tester).samples) s.isGap],
      [false, false, true, false],
    );
    expect(find.textContaining('now 512.0 KiB/s'), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
    expect(find.textContaining('last reading'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('keeps only the last ten minutes of readings', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.summaryValue = _speeds(1000, 0);
    await harness.pump(tester);
    for (var step = 1; step <= 14; step++) {
      harness.server.summaryValue = _speeds(1000 * (step + 1), 0);
      await _read(tester, harness, seconds: 60);
    }

    final samples = _painter(tester).samples;
    expect(samples.last.at.difference(samples.first.at).inMinutes, 10);
    expect(samples.first.down, 5000);
    expect(find.textContaining('last 10 minutes'), findsWidgets);
    await harness.stop(tester);
  });

  testWidgets('a rebuilt board starts the readings over', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.summaryValue = _speeds(1048576, 262144);
    await harness.pump(tester);
    harness.server.summaryValue = _speeds(3145728, 524288);
    await _read(tester, harness);
    expect(find.byKey(const ValueKey('client-speed-chart')), findsOneWidget);

    harness.now = harness.now.add(const Duration(seconds: 5));
    harness.server.summaryValue = _speeds(2097152, 131072);
    ProviderScope.containerOf(tester.element(find.byType(ServicePage)))
        .invalidate(clientBoardProvider(harness.id));
    await tester.pumpAndSettle();

    expect(find.textContaining('Collecting speed readings'), findsOneWidget);
    expect(find.byKey(const ValueKey('client-speed-chart')), findsNothing);
    harness.now = harness.now.add(const Duration(seconds: 5));
    harness.server.summaryValue = _speeds(524288, 0);
    await _pull(tester);
    expect(
      [for (final s in _painter(tester).samples) s.down],
      [2097152, 524288],
    );
    await harness.stop(tester);
  });

  testWidgets('another instance has its own readings', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    final other = _Server();
    harness.module.others['Archive'] = other;
    final otherId = await harness.app.add(harness.module, 'Archive');
    harness.server.summaryValue = _speeds(1048576, 262144);
    other.summaryValue = _speeds(9437184, 7340032);
    await harness.pump(tester, pageId: otherId);
    other.summaryValue = _speeds(8388608, 6291456);
    await _read(tester, harness);

    final samples = _painter(tester).samples;
    expect([for (final s in samples) s.down], [9437184, 8388608]);
    expect([for (final s in samples) s.up], [7340032, 6291456]);
    expect(find.textContaining('highest 9.0 MiB/s'), findsOneWidget);
    await harness.stop(tester);
  });

  group('while the page is on screen', () {
    Future<void> wait(
      WidgetTester tester,
      _Harness harness,
      int seconds,
    ) async {
      harness.now = harness.now.add(Duration(seconds: seconds));
      await tester.pump(Duration(seconds: seconds));
      await tester.pump();
    }

    testWidgets('reads again about every four seconds and draws each', (
      tester,
    ) async {
      final harness = await _Harness.start(tester, size: const Size(400, 2400));
      harness.server.summaryValue = _speeds(1048576, 262144);
      await harness.pump(tester);
      expect(harness.server.reads, 1);
      harness.server.summaryValue = _speeds(3145728, 524288);
      await wait(tester, harness, 4);
      expect(harness.server.reads, 2);
      harness.server.summaryValue = _speeds(2097152, 131072);
      await wait(tester, harness, 4);
      expect(harness.server.reads, 3);
      expect(
        [for (final s in _painter(tester).samples) s.down],
        [1048576, 3145728, 2097152],
      );
      await harness.stop(tester);
    });

    testWidgets('a failed read is a gap, the wait grows, then recovers', (
      tester,
    ) async {
      final harness = await _Harness.start(tester, size: const Size(400, 2400));
      harness.server.summaryValue = _speeds(1048576, 262144);
      await harness.pump(tester);
      await wait(tester, harness, 4);
      expect(harness.server.reads, 2);
      harness.server.failure = const Unreachable();
      await wait(tester, harness, 4);
      expect(harness.server.reads, 3);
      await wait(tester, harness, 7);
      expect(harness.server.reads, 3);
      await wait(tester, harness, 1);
      expect(harness.server.reads, 4);
      expect(
        [for (final s in _painter(tester).samples) s.isGap],
        [false, false, true],
      );
      harness.server.failure = null;
      await wait(tester, harness, 16);
      expect(harness.server.reads, 5);
      await wait(tester, harness, 4);
      expect(harness.server.reads, 6);
      await harness.stop(tester);
    });

    testWidgets('does not read in the background and reads on return', (
      tester,
    ) async {
      final harness = await _Harness.start(tester, size: const Size(400, 2400));
      await harness.pump(tester);
      for (final step in const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(step);
      }
      await wait(tester, harness, 120);
      expect(harness.server.reads, 1);
      for (final step in const [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(step);
      }
      await wait(tester, harness, 1);
      expect(harness.server.reads, greaterThan(1));
      await harness.stop(tester);
    });

    testWidgets('stops reading when the page is left', (tester) async {
      final harness = await _Harness.start(tester, size: const Size(400, 2400));
      await harness.pump(tester);
      await wait(tester, harness, 4);
      expect(harness.server.reads, 2);
      await tester.pumpWidget(const SizedBox.shrink());
      await wait(tester, harness, 120);
      expect(harness.server.reads, 2);
      await harness.stop(tester);
    });

    testWidgets('a pull on top of a running read joins it, one point', (
      tester,
    ) async {
      final harness = await _Harness.start(tester, size: const Size(400, 2400));
      harness.server.summaryValue = _speeds(1048576, 262144);
      await harness.pump(tester);
      final gate = Completer<void>();
      harness.server.hold = gate;
      await wait(tester, harness, 4);
      expect(harness.server.reads, 2);
      harness.now = harness.now.add(const Duration(seconds: 1));
      await tester.dragFrom(const Offset(200, 120), const Offset(0, 400));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(harness.server.reads, 2);
      expect(harness.server.widest, 1);
      harness.server.hold = null;
      gate.complete();
      await tester.pumpAndSettle();
      expect(harness.server.reads, 2);
      expect(_painter(tester).samples, hasLength(2));
      await wait(tester, harness, 3);
      expect(harness.server.reads, 2);
      await wait(tester, harness, 1);
      expect(harness.server.reads, 3);
      await harness.stop(tester);
    });

    testWidgets('only the instance on screen is read', (tester) async {
      final harness = await _Harness.start(tester, size: const Size(400, 2400));
      final other = _Server();
      harness.module.others['Archive'] = other;
      await harness.app.add(harness.module, 'Archive');
      await harness.pump(tester);
      await wait(tester, harness, 4);
      await wait(tester, harness, 4);
      expect(harness.server.reads, 3);
      expect(other.reads, 0);
      await harness.stop(tester);
    });

    testWidgets('the Home tile reads on its own too', (tester) async {
      final harness = await _Harness.start(
        tester,
        size: const Size(400, 2400),
        tiles: true,
      );
      await harness.pump(tester);
      final first = harness.server.reads;
      await wait(tester, harness, 4);
      expect(harness.server.reads, first + 1);
      await wait(tester, harness, 4);
      expect(harness.server.reads, first + 2);
      await harness.stop(tester);
    });
  });

  testWidgets('wraps long text on a small phone at 300% text', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(320, 2400));
    harness.server.summaryValue = _with(
      connection: ClientConnection.firewalled,
      freeSpace: 2147483648,
      downLimit: 2097152,
      ratio: 1,
    );
    await harness.pump(tester, textScale: 3);

    expectTextFits(find.text('Completed or seeding'));
    expectTextFits(
      find.text('Firewalled: incoming connections may be blocked'),
    );
    expectTextFits(find.text('Low disk space: 2.0 GiB free'));
    expect(tester.takeException(), isNull);
    await harness.stop(tester);
  });

  const firewalled = ClientSummary(
    downloading: 2,
    completed: 5,
    stalled: 1,
    paused: 3,
    errored: 1,
    total: 12,
    downSpeed: 1572864,
    upSpeed: 262144,
    downLimit: 2097152,
    upLimit: 524288,
    connection: ClientConnection.firewalled,
    freeSpace: 2147483648,
    allTimeDownloaded: 10737418240,
    allTimeUploaded: 21474836480,
    ratio: 2,
  );
  const disconnected = ClientSummary(
    downloading: 0,
    completed: 0,
    stalled: 0,
    paused: 0,
    errored: 0,
    total: 0,
    downSpeed: 0,
    upSpeed: 0,
    connection: ClientConnection.disconnected,
    freeSpace: 1073741824,
  );
  final cases = <(String, bool, void Function(_Server))>[
    for (final tiles in [false, true]) ...[
      (
        '${tiles ? 'Home tile' : 'service page'} firewalled',
        tiles,
        (server) => server.summaryValue = firewalled,
      ),
      (
        '${tiles ? 'Home tile' : 'service page'} disconnected',
        tiles,
        (server) => server.summaryValue = disconnected,
      ),
    ],
    (
      'service page with a failed read',
      false,
      (server) => server.failure = const Unreachable(),
    ),
  ];
  for (final (label, failing) in [
    ('speed graph', false),
    ('speed graph after a failed read', true),
  ]) {
    for (final scale in [1.0, 2.0, 3.0]) {
      for (final (theme, dark, trueBlack) in [
        ('light', false, false),
        ('dark', true, false),
        ('true black', true, true),
      ]) {
        testWidgets('is accessible at 320 dp and ${(scale * 100).round()}% '
            'text, $label, $theme theme', (tester) async {
          tester.platformDispatcher.platformBrightnessTestValue = dark
              ? Brightness.dark
              : Brightness.light;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          final semantics = tester.ensureSemantics();
          final harness = await _Harness.start(
            tester,
            size: const Size(320, 640),
          );
          harness.server.summaryValue = _speeds(1048576, 262144);
          await harness.pump(tester, textScale: scale, trueBlack: trueBlack);
          harness.server.summaryValue = _speeds(3145728, 524288);
          await _read(tester, harness);
          if (failing) {
            harness.server.failure = const Unreachable();
            await _read(tester, harness);
          }

          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('client-speed-chart')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          expect(tester.takeException(), isNull);
          await expectAccessibleThroughout(
            tester,
            pages: 200,
            bothThemes: false,
          );
          semantics.dispose();
          await harness.stop(tester);
        });
      }
    }
  }
  for (final (label, tiles, setup) in cases) {
    for (final scale in [1.0, 2.0, 3.0]) {
      for (final (theme, dark, trueBlack) in [
        ('light', false, false),
        ('dark', true, false),
        ('true black', true, true),
      ]) {
        testWidgets('is accessible at 320 dp and ${(scale * 100).round()}% '
            'text, $label, $theme theme', (tester) async {
          tester.platformDispatcher.platformBrightnessTestValue = dark
              ? Brightness.dark
              : Brightness.light;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          final semantics = tester.ensureSemantics();
          final harness = await _Harness.start(
            tester,
            size: const Size(320, 640),
            tiles: tiles,
          );
          setup(harness.server);
          await harness.pump(tester, textScale: scale, trueBlack: trueBlack);

          expect(tester.takeException(), isNull);
          await expectAccessibleThroughout(
            tester,
            pages: 200,
            bothThemes: false,
          );
          semantics.dispose();
          await harness.stop(tester);
        });
      }
    }
  }
}
