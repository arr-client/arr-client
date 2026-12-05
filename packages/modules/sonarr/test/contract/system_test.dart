import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _versions = ['4.0.0.748', '4.0.20.3014', '5.0.0.3041'];

const _stems = {
  'system/status': 'system_status',
  'rootfolder': 'rootfolder',
  'health': 'health',
  'diskspace': 'diskspace',
  'command': 'command_list',
};

const _renamed = {
  '4.0.20.3014': {
    'health': 'overview_health',
    'diskspace': 'overview_diskspace',
    'command': 'system_command_list',
  },
};

String _file(String version, String path) =>
    'test/fixtures/$version/${_renamed[version]?[path] ?? _stems[path]}.json';

Object? _raw(String version, String path) =>
    jsonDecode(File(_file(version, path)).readAsStringSync());

List<Map<String, Object?>> _list(String version, String path) =>
    (_raw(version, path)! as List<Object?>).cast<Map<String, Object?>>();

class _Server extends FakeSonarr {
  _Server(this.version);

  final String version;

  Object? Function(String path)? alter;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    final path = request.path.substring('api/v3/'.length);
    if (request.method != HttpMethod.get) fail('a write: $path');
    if (always case final answer?) return answer;
    if (!_stems.containsKey(path)) fail('unexpected read $path');
    final body = alter?.call(path) ?? _raw(version, path);
    return FakeSonarr.body(jsonEncode(body));
  }
}

SystemReports _reports(Harness harness) => harness.health as SystemReports;

void main() {
  for (final version in _versions) {
    group('Sonarr $version', () {
      test('the status gives every fact the screen shows', () async {
        final server = _Server(version);
        final raw = _raw(version, 'system/status')! as Map<String, Object?>;

        final status = await ok(
          _reports(Harness(server: server)).systemStatus(),
        );

        expect(server.requests.single.path, 'api/v3/system/status');
        expect(status.version, raw['version']);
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
        final status = await ok(
          _reports(Harness(server: _Server(version))).systemStatus(),
        );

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
          ..alter = (path) => {
            ...(_raw(version, path)! as Map<String, Object?>),
            'urlBase': '/sonarr',
          };

        final status = await ok(
          _reports(Harness(server: server)).systemStatus(),
        );

        expect(status.urlBase, '/sonarr');
      });

      test(
        'the health problems keep source, level, message and wiki link',
        () async {
          final server = _Server(version);
          final raw = _list(version, 'health');

          final issues = await ok(_reports(Harness(server: server)).health());

          expect(server.requests.single.path, 'api/v3/health');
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

        final disks = await ok(_reports(Harness(server: server)).diskSpace());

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

          final roots = await ok(
            _reports(Harness(server: server)).rootFolders(),
          );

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
          ..alter = (path) => [
            for (final record in _list(version, path))
              {
                ...record,
                'unmappedFolders': [
                  {'name': 'a', 'path': '/redacted/a', 'relativePath': 'a'},
                  {'name': 'b', 'path': '/redacted/b', 'relativePath': 'b'},
                ],
                'accessible': false,
              },
          ];

        final roots = await ok(_reports(Harness(server: server)).rootFolders());

        expect(roots.map((root) => root.unmappedCount), everyElement(2));
        expect(roots.map((root) => root.accessible), everyElement(isFalse));
      });

      test('a command gives its id, name, label, state and times', () async {
        final server = _Server(version);
        final raw = _list(version, 'command');

        final tasks = await ok(_reports(Harness(server: server)).tasks());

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
      });

      test('a started or queued command is running', () async {
        final server = _Server(version)
          ..alter = (path) => [
            ..._list(version, path),
            {..._list(version, path).first, 'id': 90, 'status': 'started'},
            {
              ..._list(version, path).first,
              'id': 91,
              'status': 'queued',
              'started': null,
            },
            {..._list(version, path).first, 'id': 92, 'status': 'strange'},
          ];

        final tasks = await ok(_reports(Harness(server: server)).tasks());

        expect(
          {for (final task in tasks) task.id: task.status},
          {
            1: CommandStatus.completed,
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

      test(
        'a server that is down fails each read alone, asking once',
        () async {
          final server = _Server(version)..goOffline();
          final reports = _reports(Harness(server: server));

          expect(
            await failureOf<Object>(reports.systemStatus()),
            isA<Unreachable>(),
          );
          expect(
            await failureOf<Object>(reports.rootFolders()),
            isA<Unreachable>(),
          );
          expect(await failureOf<Object>(reports.tasks()), isA<Unreachable>());
          expect(server.requests, hasLength(3));
        },
      );

      test('a status without a version is malformed', () async {
        final server = _Server(version)
          ..alter = (path) =>
              {...(_raw(version, path)! as Map<String, Object?>)}
                ..remove('version');

        expect(
          await failureOf<Object>(
            _reports(Harness(server: server)).systemStatus(),
          ),
          isA<MalformedResponse>(),
        );
      });
    });
  }
}
