import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _stems = {
  'system/status': 'system_status',
  'rootfolder': 'rootfolder',
  'health': 'overview_health',
  'diskspace': 'overview_diskspace',
  'command': 'command_list',
  'system/task': 'system_task',
  'update': 'update_list',
  'log?warn': 'log_warn',
  'log?error': 'log_warn',
  'log?info': 'log_info',
  'log?all': 'log_info',
};

Object? _raw(String stem, [String version = recordedVersion]) {
  final name = _stems[stem]!;
  return stem.startsWith('log') || stem == 'system/status'
      ? record(name, version)
      : records(name, version);
}

List<Map<String, Object?>> _list(String stem) =>
    (_raw(stem)! as List<Object?>).cast<Map<String, Object?>>();

Map<String, Object?> _page(String stem) => _raw(stem)! as Map<String, Object?>;

class _Server extends FakeReadarr {
  _Server([this.version = recordedVersion]);

  final String version;

  Object? Function(String stem)? alter;

  bool offline = false;

  int? status;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    final path = request.path.substring('api/v1/'.length);
    if (request.method != HttpMethod.get) fail('a write: $path');
    if (request.body != null) fail('a body on a read: $path');
    if (offline) return const Err(HttpError(Unreachable()));
    if (status != null) {
      return FakeReadarr.body('{"message":"x"}', status: status!);
    }
    final stem = path == 'log'
        ? 'log?${request.query['level']?.single ?? 'all'}'
        : path;
    if (!_stems.containsKey(stem)) fail('unexpected read $stem');
    return FakeReadarr.body(
      jsonEncode(alter?.call(stem) ?? _raw(stem, version)),
    );
  }
}

SystemReports _reports(_Server server) =>
    Harness(server: server).health as SystemReports;

void main() {
  test('every read of the Bookshelf recordings is understood', () async {
    final reports = _reports(_Server(bookshelfVersion));

    expect((await ok(reports.systemStatus())).version, isNotEmpty);
    expect(await ok(reports.health()), isNotEmpty);
    expect(await ok(reports.diskSpace()), isNotEmpty);
    expect(await ok(reports.rootFolders()), hasLength(1));
    expect(await ok(reports.tasks()), isNotEmpty);
    expect(await ok(reports.scheduledTasks()), isNotEmpty);
    expect(await ok(reports.updates()), isNotEmpty);
    expect((await ok(reports.events())).entries, isNotEmpty);
    expect(
      (await ok(reports.events(atLeast: ServerLogLevel.warn))).entries,
      isNotEmpty,
    );
  });

  test('the status gives every fact the screen shows', () async {
    final server = _Server();
    final raw = _page('system/status');

    final status = await ok(_reports(server).systemStatus());

    expect(server.requests.single.path, 'api/v1/system/status');
    expect(server.requests.single.query, isEmpty);
    expect(status.version, raw['version']);
    expect(status.version, recordedVersion);
    expect(status.instanceName, raw['instanceName']);
    expect(status.branch, raw['branch']);
    expect(status.buildTime, DateTime.parse(raw['buildTime']! as String));
    expect(status.startTime, DateTime.parse(raw['startTime']! as String));
    expect(status.mode, raw['mode']);
    expect(status.urlBase, isNull);
    expect(status.runtimeName, raw['runtimeName']);
    expect(status.runtimeVersion, raw['runtimeVersion']);
    expect(status.osName, raw['osName']);
    expect(status.osVersion, raw['osVersion']);
    expect(status.databaseType, raw['databaseType']);
    expect(status.databaseVersion, raw['databaseVersion']);
    expect(status.migrationVersion, raw['migrationVersion']);
    expect(status.appDataPath, raw['appData']);
    expect(status.startupPath, raw['startupPath']);
    expect(status.packageVersion, raw['packageVersion']);
    expect(status.packageAuthor, raw['packageAuthor']);
    expect(status.packageUpdateMechanism, raw['packageUpdateMechanism']);
    expect(status.isDocker, raw['isDocker']);
    expect(status.isContainerized, raw['isContainerized'] == true);
  });

  test('the uptime counts from the start time', () async {
    final status = await ok(_reports(_Server()).systemStatus());

    expect(
      status.uptime(status.startTime!.add(const Duration(hours: 50))),
      const Duration(hours: 50),
    );
    expect(
      status.uptime(status.startTime!.subtract(const Duration(hours: 1))),
      isNull,
    );
  });

  test('a url base that is set is kept', () async {
    final server = _Server()
      ..alter = (stem) => {..._page(stem), 'urlBase': '/readarr'};

    final status = await ok(_reports(server).systemStatus());

    expect(status.urlBase, '/readarr');
  });

  test('a status without a version is malformed', () async {
    final server = _Server()
      ..alter = (stem) => {..._page(stem)}..remove('version');

    expect(
      await failureOf(_reports(server).systemStatus()),
      isA<MalformedResponse>(),
    );
  });

  test('the health problems keep source, level, message and link', () async {
    final server = _Server();
    final raw = _list('health');

    final issues = await ok(_reports(server).health());

    expect(server.requests.single.path, 'api/v1/health');
    expect(server.requests.single.query, isEmpty);
    expect(issues, hasLength(raw.length));
    for (final (index, issue) in issues.indexed) {
      expect(issue.source, raw[index]['source']);
      expect(issue.level.name, raw[index]['type']);
      expect(issue.message, raw[index]['message']);
      expect(issue.helpUrl, Uri.parse(raw[index]['wikiUrl']! as String));
    }
  });

  test('a disk gives its path, free and total space', () async {
    final server = _Server();
    final raw = _list('diskspace');
    final reports = _reports(server);

    final disks = await ok(reports.diskSpace());

    expect(reports.providesDiskSpace, isTrue);
    expect(server.requests.single.path, 'api/v1/diskspace');
    expect(disks, hasLength(raw.length));
    for (final (index, disk) in disks.indexed) {
      expect(disk.path, raw[index]['path']);
      expect(disk.free, raw[index]['freeSpace']);
      expect(disk.total, raw[index]['totalSpace']);
    }
  });

  test('a root folder gives its path and free space', () async {
    final server = _Server();
    final raw = _list('rootfolder');

    final roots = await ok(_reports(server).rootFolders());

    expect(server.requests.single.path, 'api/v1/rootfolder');
    expect(roots, hasLength(raw.length));
    for (final (index, root) in roots.indexed) {
      expect(root.id, raw[index]['id']);
      expect(root.path, raw[index]['path']);
      expect(root.accessible, raw[index]['accessible']);
      expect(root.freeSpace, raw[index]['freeSpace']);
      expect(root.unmappedCount, isNull);
    }
  });

  test('a root folder that cannot be read says so', () async {
    final server = _Server()
      ..alter = (stem) => [
        for (final record in _list(stem)) {...record, 'accessible': false},
      ];

    final roots = await ok(_reports(server).rootFolders());

    expect(roots.map((root) => root.accessible), everyElement(isFalse));
  });

  test('a command gives its id, name, label, state and times', () async {
    final server = _Server();
    final raw = _list('command');

    final tasks = await ok(_reports(server).tasks());

    expect(server.requests.single.path, 'api/v1/command');
    expect(server.requests.single.query, isEmpty);
    expect(tasks, hasLength(raw.length));
    for (final (index, task) in tasks.indexed) {
      expect(task.id, raw[index]['id']);
      expect(task.name, raw[index]['name']);
      expect(task.label, raw[index]['commandName']);
      expect(task.status.name, raw[index]['status']);
      expect(task.queued, DateTime.parse(raw[index]['queued']! as String));
      expect(task.started, DateTime.parse(raw[index]['started']! as String));
      expect(task.isRunning, isFalse);
    }
    expect(
      tasks.map((task) => task.status),
      everyElement(CommandStatus.completed),
    );
  });

  test('a started or queued command is running', () async {
    final server = _Server()
      ..alter = (stem) => [
        ..._list(stem),
        {..._list(stem).first, 'id': 90, 'status': 'started'},
        {..._list(stem).first, 'id': 91, 'status': 'queued', 'started': null},
        {..._list(stem).first, 'id': 92, 'status': 'strange'},
      ];

    final tasks = await ok(_reports(server).tasks());

    expect(
      {
        for (final task in tasks.where((task) => task.id > 50))
          task.id: task.status,
      },
      {
        90: CommandStatus.started,
        91: CommandStatus.queued,
        92: CommandStatus.unknown,
      },
    );
    expect(tasks.where((task) => task.isRunning).map((task) => task.id), [
      90,
      91,
    ]);
  });

  test('a scheduled task gives its name, interval and times', () async {
    final server = _Server();
    final raw = _list('system/task');

    final tasks = await ok(_reports(server).scheduledTasks());

    expect(server.requests.single.path, 'api/v1/system/task');
    expect(server.requests.single.query, isEmpty);
    expect(tasks, hasLength(raw.length));
    for (final (index, task) in tasks.indexed) {
      expect(task.id, raw[index]['id']);
      expect(task.name, raw[index]['name']);
      expect(task.command, raw[index]['taskName']);
      expect(task.interval, Duration(minutes: raw[index]['interval']! as int));
      expect(
        task.nextRun,
        DateTime.parse(raw[index]['nextExecution']! as String),
      );
    }
  });

  test('a task that has never run has no last run and no duration', () async {
    final tasks = await ok(_reports(_Server()).scheduledTasks());
    final raw = _list('system/task');
    final never = [
      for (final (index, task) in tasks.indexed)
        if ((raw[index]['lastStartTime']! as String).startsWith('0001')) task,
    ];
    final ran = [
      for (final (index, task) in tasks.indexed)
        if (!(raw[index]['lastStartTime']! as String).startsWith('0001')) task,
    ];

    expect(never, isNotEmpty);
    for (final task in never) {
      expect(task.hasRun, isFalse);
      expect(task.lastRun, isNull);
      expect(task.lastDuration, isNull);
    }
    expect(ran, isNotEmpty);
    for (final task in ran) {
      expect(task.hasRun, isTrue);
      expect(task.lastRun, isNotNull);
      expect(task.lastDuration, isNotNull);
    }
  });

  test('a task without a name is malformed', () async {
    final server = _Server()
      ..alter = (stem) => [
        {'id': 1, 'interval': 15},
      ];

    expect(
      await failureOf(_reports(server).scheduledTasks()),
      isA<MalformedResponse>(),
    );
  });

  test('the updates give version, state, date and changes', () async {
    final server = _Server();
    final raw = _list('update');

    final updates = await ok(_reports(server).updates());

    expect(server.requests.single.path, 'api/v1/update');
    expect(server.requests.single.query, isEmpty);
    expect(updates, hasLength(raw.length));
    for (final (index, update) in updates.indexed) {
      final changes =
          raw[index]['changes'] as Map<String, Object?>? ?? const {};
      expect(update.version, raw[index]['version']);
      expect(update.branch, raw[index]['branch']);
      expect(update.installed, raw[index]['installed']);
      expect(update.latest, raw[index]['latest']);
      expect(update.installable, raw[index]['installable']);
      expect(
        update.releasedAt,
        DateTime.parse(raw[index]['releaseDate']! as String),
      );
      expect(update.added, changes['new'] ?? isEmpty);
      expect(update.fixed, changes['fixed'] ?? isEmpty);
    }
  });

  test('the latest version being installed is up to date', () async {
    final updates = await ok(_reports(_Server()).updates());

    expect(updateAvailability(updates), UpdateAvailability.upToDate);
    final latest = updates.singleWhere((update) => update.latest);
    expect(latest.installed, isTrue);
    expect(latest.installable, isFalse);
  });

  test('a latest version that can be installed is an update', () async {
    final server = _Server()
      ..alter = (stem) => [
        for (final record in _list(stem))
          {...record, 'installed': false, 'installable': true},
      ];

    final updates = await ok(_reports(server).updates());

    expect(updateAvailability(updates), UpdateAvailability.available);
  });

  test('a latest version that is not installable is not an update', () async {
    final server = _Server()
      ..alter = (stem) => [
        for (final record in _list(stem))
          {...record, 'installed': false, 'installable': false},
      ];

    final updates = await ok(_reports(server).updates());

    expect(updateAvailability(updates), UpdateAvailability.upToDate);
  });

  test('an empty list of updates is not known', () async {
    final server = _Server()..alter = (stem) => <Object>[];

    final updates = await ok(_reports(server).updates());

    expect(updates, isEmpty);
    expect(updateAvailability(updates), UpdateAvailability.unknown);
  });

  test('the first events request asks for one page, newest first', () async {
    final server = _Server();

    await ok(_reports(server).events(atLeast: ServerLogLevel.warn));

    expect(server.requests.single.path, 'api/v1/log');
    expect(server.requests.single.query, {
      'page': ['1'],
      'pageSize': ['50'],
      'sortKey': ['time'],
      'sortDirection': ['descending'],
      'level': ['warn'],
    });
  });

  test('no level asks for every level', () async {
    final server = _Server();

    await ok(_reports(server).events(page: 3, pageSize: 20));

    expect(server.requests.single.query.containsKey('level'), isFalse);
    expect(server.requests.single.query['page'], ['3']);
    expect(server.requests.single.query['pageSize'], ['20']);
  });

  test('each level is asked for by its own name', () async {
    for (final (level, name) in [
      (ServerLogLevel.info, 'info'),
      (ServerLogLevel.warn, 'warn'),
      (ServerLogLevel.error, 'error'),
    ]) {
      final server = _Server();

      await ok(_reports(server).events(atLeast: level));

      expect(server.requests.single.query['level'], [name]);
    }
  });

  test('an event gives its time, level, source, message, exception', () async {
    final raw = _page('log?info');
    final records = (raw['records']! as List<Object?>)
        .cast<Map<String, Object?>>();
    final record = {
      ...records.first,
      'level': 'error',
      'exception': 'System.Exception: boom',
      'exceptionType': 'System.Exception',
    };
    final server = _Server()
      ..alter = (stem) => {
        ...raw,
        'records': [record, ...records.skip(1)],
      };

    final page = await ok(_reports(server).events());

    expect(page.total, raw['totalRecords']);
    expect(page.entries, hasLength(records.length));
    final entry = page.entries.singleWhere((entry) => entry.id == record['id']);
    expect(entry.level, ServerLogLevel.error);
    expect(entry.time, DateTime.parse(record['time']! as String));
    expect(entry.logger, record['logger']);
    expect(entry.message, record['message']);
    expect(entry.exception, record['exception']);
    expect(entry.exceptionType, record['exceptionType']);
    expect(
      page.entries.map((entry) => entry.level),
      containsAll([
        ServerLogLevel.info,
        ServerLogLevel.warn,
        ServerLogLevel.error,
      ]),
    );
  });

  test('an event without an exception has none', () async {
    final page = await ok(_reports(_Server()).events());

    final plain = page.entries.where(
      (entry) => entry.level == ServerLogLevel.info,
    );
    expect(plain, isNotEmpty);
    expect(plain.map((entry) => entry.exception), everyElement(isNull));
    expect(plain.map((entry) => entry.exceptionType), everyElement(isNull));
  });

  test('a level the app does not know is kept as unknown', () async {
    final server = _Server()
      ..alter = (stem) {
        final page = _page(stem);
        return {
          ...page,
          'records': [
            for (final record in page['records']! as List<Object?>)
              {...(record! as Map<String, Object?>), 'level': 'loud'},
          ],
        };
      };

    final page = await ok(_reports(server).events());

    expect(
      page.entries.map((entry) => entry.level),
      everyElement(ServerLogLevel.unknown),
    );
  });

  test('a page whose records are not a list is malformed', () async {
    final server = _Server()..alter = (stem) => {'page': 1, 'records': 'none'};

    expect(
      await failureOf(_reports(server).events()),
      isA<MalformedResponse>(),
    );
  });

  test('a page with no records, or null records, is an empty list', () async {
    for (final body in [
      {'page': 1, 'pageSize': 50, 'totalRecords': 0},
      {'page': 1, 'pageSize': 50, 'totalRecords': 0, 'records': null},
      {'page': 1, 'pageSize': 50, 'totalRecords': 0, 'records': <Object>[]},
    ]) {
      final server = _Server()..alter = (stem) => body;

      final page = await ok(_reports(server).events());

      expect(page.entries, isEmpty);
      expect(page.total, 0);
    }
  });

  test('a list where an object is expected is malformed', () async {
    final server = _Server()..alter = (stem) => <Object>[];
    final reports = _reports(server);

    expect(await failureOf(reports.events()), isA<MalformedResponse>());
    expect(await failureOf(reports.systemStatus()), isA<MalformedResponse>());
  });

  test('an unreachable server fails every read once', () async {
    final server = _Server()..offline = true;
    final reports = _reports(server);

    expect(await failureOf(reports.systemStatus()), isA<Unreachable>());
    expect(await failureOf(reports.rootFolders()), isA<Unreachable>());
    expect(await failureOf(reports.tasks()), isA<Unreachable>());
    expect(await failureOf(reports.scheduledTasks()), isA<Unreachable>());
    expect(await failureOf(reports.updates()), isA<Unreachable>());
    expect(await failureOf(reports.events()), isA<Unreachable>());
    expect(await failureOf(reports.health()), isA<Unreachable>());
    expect(await failureOf(reports.diskSpace()), isA<Unreachable>());
    expect(server.requests, hasLength(8));
  });

  for (final (code, type) in [
    (401, AuthFailed),
    (403, Forbidden),
    (404, NotFound),
    (500, ServerError),
    (504, ServerError),
  ]) {
    test('a $code answer fails every read as $type', () async {
      final server = _Server()..status = code;
      final reports = _reports(server);
      final failures = [
        await failureOf(reports.systemStatus()),
        await failureOf(reports.rootFolders()),
        await failureOf(reports.tasks()),
        await failureOf(reports.scheduledTasks()),
        await failureOf(reports.updates()),
        await failureOf(reports.events()),
        await failureOf(reports.health()),
        await failureOf(reports.diskSpace()),
      ];

      expect(failures.map((failure) => failure.runtimeType), [
        for (var i = 0; i < failures.length; i++) type,
      ]);
      expect(server.requests, hasLength(8));
    });
  }

  test('a rejected key on one read does not hide the others', () async {
    final server = _Server();
    final reports = _reports(server);

    expect(await ok(reports.updates()), isNotEmpty);
    server.status = 401;
    expect(await failureOf(reports.updates()), isA<AuthFailed>());
    server.status = null;
    expect(await ok(reports.updates()), isNotEmpty);
  });
}
