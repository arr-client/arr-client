import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'library_support.dart';
import 'overview_support.dart';

const _versions = ['5.6.0.8846', '7.0.3.10918'];

const _stems = {
  'system/status': 'system_status',
  'rootfolder': 'rootfolder',
  'health': 'health',
  'diskspace': 'diskspace',
  'command': 'command_list',
  'system/task': 'system_task',
  'update': 'update_list',
  'log?warn': 'log_warn',
  'log?error': 'log_warn',
  'log?info': 'log_info',
  'log?all': 'log_info',
};

Object? _raw(String version, String stem) => jsonDecode(
  File('test/fixtures/versions/$version/${_stems[stem]}.json')
      .readAsStringSync(),
);

List<Map<String, Object?>> _list(String version, String stem) =>
    (_raw(version, stem)! as List<Object?>).cast<Map<String, Object?>>();

Map<String, Object?> _page(String version, String stem) =>
    _raw(version, stem)! as Map<String, Object?>;

class _Server extends FakeRadarr {
  _Server(this.version);

  final String version;

  Object? Function(String stem)? alter;

  bool offline = false;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    final path = request.path.substring('api/v3/'.length);
    if (request.method != HttpMethod.get) fail('a write: $path');
    if (request.body != null) fail('a body on a read: $path');
    if (offline) return failedAnswer(const Unreachable());
    final stem = path == 'log'
        ? 'log?${request.query['level']?.single ?? 'all'}'
        : path;
    if (!_stems.containsKey(stem)) fail('unexpected read $stem');
    return jsonAnswer(alter?.call(stem) ?? _raw(version, stem));
  }
}

SystemReports _reports(_Server server) =>
    Harness(server).health as SystemReports;

void main() {
  for (final version in _versions) {
    group('Radarr $version', () {
      test('the status gives every fact the screen shows', () async {
        final server = _Server(version);
        final raw = _raw(version, 'system/status')! as Map<String, Object?>;

        final status = await succeed(_reports(server).systemStatus());

        expect(server.requests.single.path, 'api/v3/system/status');
        expect(server.requests.single.query, isEmpty);
        expect(status.version, raw['version']);
        expect(status.version, version);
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
        expect(status.isContainerized, raw['isContainerized'] ?? false);
      });

      test('the uptime counts from the start time', () async {
        final status = await succeed(_reports(_Server(version)).systemStatus());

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
        final server = _Server(version)
          ..alter = (stem) => {
            ...(_raw(version, stem)! as Map<String, Object?>),
            'urlBase': '/radarr',
          };

        final status = await succeed(_reports(server).systemStatus());

        expect(status.urlBase, '/radarr');
      });

      test('a status without a version is malformed', () async {
        final server = _Server(version)
          ..alter = (stem) =>
              {...(_raw(version, stem)! as Map<String, Object?>)}
                ..remove('version');

        expect(
          await failureOf(_reports(server).systemStatus()),
          isA<MalformedResponse>(),
        );
      });

      test(
        'the health problems keep source, level, message and link',
        () async {
          final server = _Server(version);
          final raw = _list(version, 'health');

          final issues = await succeed(_reports(server).health());

          expect(server.requests.single.path, 'api/v3/health');
          expect(server.requests.single.query, isEmpty);
          expect(issues, hasLength(raw.length));
          for (final (index, issue) in issues.indexed) {
            expect(issue.source, raw[index]['source']);
            expect(issue.level.name, raw[index]['type']);
            expect(issue.message, raw[index]['message']);
            expect(issue.helpUrl, Uri.parse(raw[index]['wikiUrl']! as String));
          }
        },
      );

      test('a disk gives its path, free and total space', () async {
        final server = _Server(version);
        final raw = _list(version, 'diskspace');
        final reports = _reports(server);

        final disks = await succeed(reports.diskSpace());

        expect(reports.providesDiskSpace, isTrue);
        expect(server.requests.single.path, 'api/v3/diskspace');
        expect(disks, hasLength(raw.length));
        for (final (index, disk) in disks.indexed) {
          expect(disk.path, raw[index]['path']);
          expect(disk.free, raw[index]['freeSpace']);
          expect(disk.total, raw[index]['totalSpace']);
        }
      });

      test(
        'a root folder gives its path, free space and unmapped folders',
        () async {
          final server = _Server(version);
          final raw = _list(version, 'rootfolder');

          final roots = await succeed(_reports(server).rootFolders());

          expect(server.requests.single.path, 'api/v3/rootfolder');
          expect(roots, hasLength(raw.length));
          for (final (index, root) in roots.indexed) {
            expect(root.id, raw[index]['id']);
            expect(root.path, raw[index]['path']);
            expect(root.accessible, raw[index]['accessible']);
            expect(root.freeSpace, raw[index]['freeSpace']);
            expect(
              root.unmappedCount,
              (raw[index]['unmappedFolders']! as List<Object?>).length,
            );
          }
        },
      );

      test('unmapped folders are counted', () async {
        final server = _Server(version)
          ..alter = (stem) => [
            for (final record in _list(version, stem))
              {
                ...record,
                'unmappedFolders': [
                  {'name': 'a', 'path': '/redacted/a', 'relativePath': 'a'},
                  {'name': 'b', 'path': '/redacted/b', 'relativePath': 'b'},
                ],
                'accessible': false,
              },
          ];

        final roots = await succeed(_reports(server).rootFolders());

        expect(roots.map((root) => root.unmappedCount), everyElement(2));
        expect(roots.map((root) => root.accessible), everyElement(isFalse));
      });

      test('a command gives its id, name, label, state and times', () async {
        final server = _Server(version);
        final raw = _list(version, 'command');

        final tasks = await succeed(_reports(server).tasks());

        expect(server.requests.single.path, 'api/v3/command');
        expect(server.requests.single.query, isEmpty);
        expect(tasks, hasLength(raw.length));
        for (final (index, task) in tasks.indexed) {
          expect(task.id, raw[index]['id']);
          expect(task.name, raw[index]['name']);
          expect(task.label, raw[index]['commandName']);
          expect(task.title, raw[index]['commandName']);
          expect(task.status.name, raw[index]['status']);
          expect(task.queued, DateTime.parse(raw[index]['queued']! as String));
          expect(
            task.started,
            DateTime.parse(raw[index]['started']! as String),
          );
          expect(task.isRunning, isFalse);
        }
        expect(
          tasks.map((task) => task.status),
          containsAll([CommandStatus.completed, CommandStatus.failed]),
        );
      });

      test('a started or queued command is running', () async {
        final server = _Server(version)
          ..alter = (stem) => [
            ..._list(version, stem),
            {..._list(version, stem).first, 'id': 90, 'status': 'started'},
            {
              ..._list(version, stem).first,
              'id': 91,
              'status': 'queued',
              'started': null,
            },
            {..._list(version, stem).first, 'id': 92, 'status': 'strange'},
          ];

        final tasks = await succeed(_reports(server).tasks());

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
        expect(tasks.singleWhere((task) => task.id == 91).started, isNull);
      });

      test('a scheduled task gives its name, interval and times', () async {
        final server = _Server(version);
        final raw = _list(version, 'system/task');

        final tasks = await succeed(_reports(server).scheduledTasks());

        expect(server.requests.single.path, 'api/v3/system/task');
        expect(server.requests.single.query, isEmpty);
        expect(tasks, hasLength(raw.length));
        for (final (index, task) in tasks.indexed) {
          expect(task.id, raw[index]['id']);
          expect(task.name, raw[index]['name']);
          expect(task.command, raw[index]['taskName']);
          expect(
            task.interval,
            Duration(minutes: raw[index]['interval']! as int),
          );
          expect(
            task.nextRun,
            DateTime.parse(raw[index]['nextExecution']! as String),
          );
        }
      });

      test(
        'a task that has never run has no last run and no duration',
        () async {
          final tasks = await succeed(
            _reports(_Server(version)).scheduledTasks(),
          );
          final raw = _list(version, 'system/task');
          final never = [
            for (final (index, task) in tasks.indexed)
              if ((raw[index]['lastStartTime']! as String).startsWith('0001'))
                task,
          ];

          expect(never, isNotEmpty);
          for (final task in never) {
            expect(task.hasRun, isFalse);
            expect(task.lastRun, isNull);
            expect(task.lastDuration, isNull);
          }
        },
      );

      test('a task that ran gives its last run and its duration', () async {
        final server = _Server(version)
          ..alter = (stem) => [
            for (final record in _list(version, stem))
              {
                ...record,
                'lastStartTime': '2026-11-26T11:00:00Z',
                'lastExecution': '2026-11-26T11:00:05Z',
                'lastDuration': '00:00:05.25',
              },
          ];

        final tasks = await succeed(_reports(server).scheduledTasks());

        for (final task in tasks) {
          expect(task.hasRun, isTrue);
          expect(task.lastRun, DateTime.utc(2026, 11, 26, 11, 0, 5));
          expect(
            task.lastDuration,
            const Duration(seconds: 5, milliseconds: 250),
          );
        }
      });

      test('a duration with days and one without are both read', () async {
        final server = _Server(version)
          ..alter = (stem) => [
            for (final (index, record) in _list(version, stem).indexed)
              {
                ...record,
                'lastStartTime': '2026-11-26T11:00:00Z',
                'lastExecution': '2026-11-26T11:00:00Z',
                'lastDuration': index == 0 ? '1.02:03:04.5' : '00:01:30',
              },
          ];

        final tasks = await succeed(_reports(server).scheduledTasks());

        expect(
          tasks.first.lastDuration,
          const Duration(
            days: 1,
            hours: 2,
            minutes: 3,
            seconds: 4,
            milliseconds: 500,
          ),
        );
        expect(
          tasks.skip(1).map((task) => task.lastDuration),
          everyElement(const Duration(minutes: 1, seconds: 30)),
        );
      });

      test('a task without a name is malformed', () async {
        final server = _Server(version)
          ..alter = (stem) => [
            {'id': 1, 'interval': 15},
          ];

        expect(
          await failureOf(_reports(server).scheduledTasks()),
          isA<MalformedResponse>(),
        );
      });

      test('the updates give version, state, date and changes', () async {
        final server = _Server(version);
        final raw = _list(version, 'update');

        final updates = await succeed(_reports(server).updates());

        expect(server.requests.single.path, 'api/v3/update');
        expect(server.requests.single.query, isEmpty);
        expect(updates, hasLength(raw.length));
        for (final (index, update) in updates.indexed) {
          final changes = raw[index]['changes']! as Map<String, Object?>;
          expect(update.version, raw[index]['version']);
          expect(update.branch, raw[index]['branch']);
          expect(update.installed, raw[index]['installed']);
          expect(update.latest, raw[index]['latest']);
          expect(update.installable, raw[index]['installable']);
          expect(
            update.releasedAt,
            DateTime.parse(raw[index]['releaseDate']! as String),
          );
          expect(update.added, changes['new']);
          expect(update.fixed, changes['fixed']);
        }
      });

      test(
        'an update is available only when the latest is installable',
        () async {
          final updates = await succeed(_reports(_Server(version)).updates());

          expect(
            updateAvailability(updates),
            version == '5.6.0.8846'
                ? UpdateAvailability.available
                : UpdateAvailability.upToDate,
          );
          final latest = updates.singleWhere((update) => update.latest);
          expect(latest.installed, version != '5.6.0.8846');
          expect(latest.installable, version == '5.6.0.8846');
        },
      );

      test(
        'a latest version that is not installable is not an update',
        () async {
          final server = _Server(version)
            ..alter = (stem) => [
              for (final record in _list(version, stem))
                {...record, 'installed': false, 'installable': false},
            ];

          final updates = await succeed(_reports(server).updates());

          expect(updateAvailability(updates), UpdateAvailability.upToDate);
        },
      );

      test(
        'without installable, a latest that is not installed is an update',
        () async {
          final server = _Server(version)
            ..alter = (stem) => [
              for (final record in _list(version, stem))
                {...record, 'installed': false}..remove('installable'),
            ];

          final updates = await succeed(_reports(server).updates());

          expect(
            updates.map((update) => update.installable),
            everyElement(isNull),
          );
          expect(updateAvailability(updates), UpdateAvailability.available);
        },
      );

      test('an empty list of updates is not known', () async {
        final server = _Server(version)..alter = (stem) => <Object>[];

        final updates = await succeed(_reports(server).updates());

        expect(updates, isEmpty);
        expect(updateAvailability(updates), UpdateAvailability.unknown);
      });

      test(
        'the first events request asks for one page, newest first',
        () async {
          final server = _Server(version);

          await succeed(_reports(server).events(atLeast: ServerLogLevel.warn));

          expect(server.requests.single.path, 'api/v3/log');
          expect(server.requests.single.query, {
            'page': ['1'],
            'pageSize': ['50'],
            'sortKey': ['time'],
            'sortDirection': ['descending'],
            'level': ['warn'],
          });
        },
      );

      test('no level asks for every level', () async {
        final server = _Server(version);

        await succeed(_reports(server).events(page: 3, pageSize: 20));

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
          final server = _Server(version);

          await succeed(_reports(server).events(atLeast: level));

          expect(server.requests.single.query['level'], [name]);
        }
      });

      test(
        'an event gives its time, level, source, message and exception',
        () async {
          final raw = _page(version, 'log?error');
          final record =
              (raw['records']! as List<Object?>).first! as Map<String, Object?>;

          final page = await succeed(
            _reports(_Server(version)).events(atLeast: ServerLogLevel.error),
          );

          expect(page.total, raw['totalRecords']);
          expect(
            page.entries,
            hasLength((raw['records']! as List<Object?>).length),
          );
          final entry = page.entries.first;
          expect(entry.id, record['id']);
          expect(entry.level, ServerLogLevel.error);
          expect(entry.time, DateTime.parse(record['time']! as String));
          expect(entry.logger, record['logger']);
          expect(entry.message, record['message']);
          expect(entry.exception, record['exception']);
          expect(entry.exceptionType, record['exceptionType']);
        },
      );

      test('an event without an exception has none', () async {
        final page = await succeed(_reports(_Server(version)).events());

        final plain = page.entries.where(
          (entry) => entry.level == ServerLogLevel.info,
        );
        expect(plain, isNotEmpty);
        expect(plain.map((entry) => entry.exception), everyElement(isNull));
        expect(plain.map((entry) => entry.exceptionType), everyElement(isNull));
      });

      test('a level the app does not know is kept as unknown', () async {
        final server = _Server(version)
          ..alter = (stem) {
            final page = _page(version, stem);
            return {
              ...page,
              'records': [
                for (final record in page['records']! as List<Object?>)
                  {...(record! as Map<String, Object?>), 'level': 'loud'},
              ],
            };
          };

        final page = await succeed(_reports(server).events());

        expect(
          page.entries.map((entry) => entry.level),
          everyElement(ServerLogLevel.unknown),
        );
      });

      test('a page whose records are not a list is malformed', () async {
        final server = _Server(version)
          ..alter = (stem) => {'page': 1, 'records': 'none'};

        expect(
          await failureOf(_reports(server).events()),
          isA<MalformedResponse>(),
        );
      });

      test(
        'a page with no records, or null records, is an empty list',
        () async {
          for (final body in [
            {'page': 1, 'pageSize': 50, 'totalRecords': 0},
            {'page': 1, 'pageSize': 50, 'totalRecords': 0, 'records': null},
            {
              'page': 1,
              'pageSize': 50,
              'totalRecords': 0,
              'records': <Object>[],
            },
          ]) {
            final server = _Server(version)..alter = (stem) => body;

            final page = await succeed(_reports(server).events());

            expect(page.entries, isEmpty);
            expect(page.total, 0);
          }
        },
      );

      test('a list where an object is expected is malformed', () async {
        final server = _Server(version)..alter = (stem) => <Object>[];
        final reports = _reports(server);

        expect(await failureOf(reports.events()), isA<MalformedResponse>());
        expect(
          await failureOf(reports.systemStatus()),
          isA<MalformedResponse>(),
        );
      });

      test('an unreachable server fails every read once', () async {
        final server = _Server(version)..offline = true;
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
    });
  }

  test('a task with no run time keeps the others', () async {
    final server = _Server('7.0.3.10918')
      ..alter = (stem) => [
        {
          'id': 1,
          'name': 'Backup',
          'interval': 0,
          'lastStartTime': '0001-01-01T00:00:00Z',
          'nextExecution': '0001-01-01T00:00:00Z',
        },
      ];

    final task = (await succeed(_reports(server).scheduledTasks())).single;

    expect(task.interval, Duration.zero);
    expect(task.nextRun, isNull);
    expect(task.lastRun, isNull);
  });
}
