library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/status/status_screen.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';

final noon = DateTime.utc(2026, 11, 26, 12);

const gb = 1024 * 1024 * 1024;

class StatusServer {
  var status = SystemStatus(
    version: '4.0.20.3014',
    instanceName: 'Sonarr',
    branch: 'main',
    buildTime: DateTime.utc(2026, 9, 16, 16, 37),
    startTime: DateTime.utc(2026, 11, 24, 6),
    mode: 'console',
    urlBase: null,
    runtimeName: '.NET',
    runtimeVersion: '6.0.13',
    osName: 'alpine',
    osVersion: '3.24.2',
    databaseType: 'sqLite',
    databaseVersion: '3.53.4',
    migrationVersion: 217,
    appDataPath: '/config',
    startupPath: '/app/sonarr/bin',
    packageVersion: '4.0.20.3014-ls329',
    packageAuthor: '[linuxserver.io](https://linuxserver.io)',
    packageUpdateMechanism: 'docker',
    isDocker: true,
  );

  var issues = <HealthIssue>[];
  var disks = <DiskSpace>[];
  var roots = <RootFolder>[];
  var tasks = <ServerTask>[];

  final failures = <String, ServiceFailure>{};

  final reads = <String, int>{};

  ServiceResult<T> answer<T>(String name, T value) async {
    reads.update(name, (n) => n + 1, ifAbsent: () => 1);
    final failure = failures[name];
    return failure == null ? Ok(value) : Err(failure);
  }
}

class _Reports implements SystemReports {
  _Reports(this.server);

  final StatusServer server;

  @override
  bool get providesDiskSpace => true;

  @override
  ServiceResult<List<HealthIssue>> health() =>
      server.answer('health', server.issues);

  @override
  ServiceResult<List<DiskSpace>> diskSpace() =>
      server.answer('diskspace', server.disks);

  @override
  ServiceResult<SystemStatus> systemStatus() =>
      server.answer('status', server.status);

  @override
  ServiceResult<List<RootFolder>> rootFolders() =>
      server.answer('rootfolder', server.roots);

  @override
  ServiceResult<List<ServerTask>> tasks() =>
      server.answer('command', server.tasks);
}

class _Plain implements HealthProvider {
  @override
  bool get providesDiskSpace => true;

  @override
  ServiceResult<List<HealthIssue>> health() async => const Ok([]);

  @override
  ServiceResult<List<DiskSpace>> diskSpace() async => const Ok([]);
}

class StatusModule extends FakeModule {
  StatusModule(this.server, {this.plain = false})
    : super(
        'shows',
        itemKind: MediaKind.series,
        category: ModuleCategory.series,
        offers: {CapabilityKind.health},
      );

  final StatusServer server;
  final bool plain;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (HealthProvider) => plain ? _Plain() : _Reports(server),
      _ => null,
    };
    return found as T?;
  }
}

HealthIssue issue(
  HealthLevel level,
  String message, {
  String source = 'IndexerStatusCheck',
  String? help,
}) => HealthIssue(
  source: source,
  level: level,
  message: message,
  helpUrl: help == null ? null : Uri.parse(help),
);

ServerTask task(
  int id,
  String name,
  CommandStatus status, {
  String? label,
  DateTime? queued,
  DateTime? started,
}) => ServerTask(
  id: id,
  name: name,
  label: label,
  status: status,
  queued: queued,
  started: started,
);

class StatusHarness {
  StatusHarness._(this.app, this.server, this.id);

  final TestApp app;
  final StatusServer server;
  final String id;

  static Future<StatusHarness> start(
    WidgetTester tester, {
    Size size = const Size(400, 4000),
    bool plain = false,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = StatusServer();
    final module = StatusModule(server, plain: plain);
    final app = await TestApp.start(tester, modules: [module]);
    final id = await app.add(module, 'Shows');
    return StatusHarness._(app, server, id);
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
          clockProvider.overrideWithValue(() => noon),
        ],
        retry: (_, _) => null,
        child: MaterialApp(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: StatusScreen(instanceId: id),
        ),
      ),
    );
    await settle(tester);
    await tester.pumpAndSettle();
  }

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}

void seedStatus(StatusHarness harness) {
  harness.server
    ..issues = [
      issue(HealthLevel.notice, 'An update is available'),
      issue(
        HealthLevel.error,
        'DownloadClientStatusCheckAllClientMessage',
        source: 'DownloadClientStatusCheck',
        help: 'https://wiki.servarr.com/sonarr/system#download-clients',
      ),
      issue(
        HealthLevel.warning,
        'No indexers are available',
        source: 'IndexerSearchCheck',
        help: 'intent://nowhere',
      ),
    ]
    ..disks = const [
      DiskSpace(path: '/data', free: 50 * gb, total: 100 * gb),
      DiskSpace(path: '/media', free: 19 * gb, total: 100 * gb),
      DiskSpace(path: '/backup', free: 5 * gb, total: 100 * gb),
    ]
    ..roots = const [
      RootFolder(
        id: 1,
        path: '/data/tv',
        accessible: true,
        unmappedCount: 3,
        freeSpace: 80 * gb,
      ),
      RootFolder(
        id: 2,
        path: '/data/anime',
        accessible: false,
        unmappedCount: 0,
      ),
    ]
    ..tasks = [
      task(
        1,
        'RssSync',
        CommandStatus.started,
        label: 'Rss Sync',
        queued: DateTime.utc(2026, 11, 26, 11, 50),
        started: DateTime.utc(2026, 11, 26, 11, 55),
      ),
      task(
        2,
        'RefreshSeries',
        CommandStatus.queued,
        label: 'Refresh Series',
        queued: DateTime.utc(2026, 11, 26, 11, 58),
      ),
      task(
        3,
        'EpisodeSearch',
        CommandStatus.completed,
        label: 'Episode Search',
        started: DateTime.utc(2026, 11, 26, 10),
      ),
    ];
}
