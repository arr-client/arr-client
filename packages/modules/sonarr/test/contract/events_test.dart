import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _versions = ['4.0.0.748', '4.0.20.3014', '5.0.0.3041'];

const _stems = {
  'system/task': 'system_task',
  'update': 'update_list',
  'log?warn': 'log_warn',
  'log?error': 'log_warn',
  'log?info': 'log_info',
  'log?all': 'log_info',
};

Object? _raw(String version, String stem) => jsonDecode(
  File('test/fixtures/$version/${_stems[stem]}.json').readAsStringSync(),
);

List<Map<String, Object?>> _list(String version, String stem) =>
    (_raw(version, stem)! as List<Object?>).cast<Map<String, Object?>>();

Map<String, Object?> _page(String version, String stem) =>
    _raw(version, stem)! as Map<String, Object?>;

class _Server extends FakeSonarr {
  _Server(this.version);

  final String version;

  Object? Function(String stem)? alter;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    final path = request.path.substring('api/v3/'.length);
    if (request.method != HttpMethod.get) fail('a write: $path');
    if (always case final answer?) return answer;
    final stem = path == 'log'
        ? 'log?${request.query['level']?.single ?? 'all'}'
        : path;
    if (!_stems.containsKey(stem)) fail('unexpected read $stem');
    return FakeSonarr.body(
      jsonEncode(alter?.call(stem) ?? _raw(version, stem)),
    );
  }
}

SystemReports _reports(Harness harness) => harness.health as SystemReports;

void main() {
  for (final version in _versions) {
    group('Sonarr $version', () {
      test('a scheduled task gives its name, interval and times', () async {
        final server = _Server(version);
        final raw = _list(version, 'system/task');

        final tasks = await ok(
          _reports(Harness(server: server)).scheduledTasks(),
        );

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
          final tasks = await ok(
            _reports(Harness(server: _Server(version))).scheduledTasks(),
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
        final tasks = await ok(
          _reports(Harness(server: _Server(version))).scheduledTasks(),
        );
        final raw = _list(version, 'system/task');

        final index = raw.indexWhere((task) => task['name'] == 'Rss Sync');
        final task = tasks[index];

        expect(task.hasRun, isTrue);
        expect(
          task.lastRun,
          DateTime.parse(raw[index]['lastExecution']! as String),
        );
        final seconds = RegExp(r'(\d{2})\.(\d+)$')
            .firstMatch(raw[index]['lastDuration']! as String)!;
        expect(task.lastDuration!.inSeconds, int.parse(seconds[1]!));
        expect(task.lastDuration!.inMicroseconds, greaterThan(0));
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

        final tasks = await ok(
          _reports(Harness(server: server)).scheduledTasks(),
        );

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

      test('the updates give version, state, date and changes', () async {
        final server = _Server(version);
        final raw = _list(version, 'update');

        final updates = await ok(_reports(Harness(server: server)).updates());

        expect(server.requests.single.path, 'api/v3/update');
        expect(server.requests.single.query, isEmpty);
        expect(updates, hasLength(raw.length));
        for (final (index, update) in updates.indexed) {
          final changes = raw[index]['changes']! as Map<String, Object?>;
          expect(update.version, raw[index]['version']);
          expect(update.branch, raw[index]['branch']);
          expect(update.installed, raw[index]['installed']);
          expect(update.latest, raw[index]['latest']);
          expect(
            update.releasedAt,
            DateTime.parse(raw[index]['releaseDate']! as String),
          );
          expect(update.added, changes['new']);
          expect(update.fixed, changes['fixed']);
        }
      });

      test('an update is available only when the server says the latest is installable', () async {
        final updates = await ok(
          _reports(Harness(server: _Server(version))).updates(),
        );

        final latest = updates.singleWhere((update) => update.latest);
        expect(
          updateAvailability(updates),
          latest.installed
              ? UpdateAvailability.upToDate
              : UpdateAvailability.available,
        );
      });

      test(
        'the first events request asks for one page, newest first',
        () async {
          final server = _Server(version);

          await ok(
            _reports(Harness(server: server))
                .events(atLeast: ServerLogLevel.warn),
          );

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

        await ok(
          _reports(Harness(server: server)).events(page: 3, pageSize: 20),
        );

        expect(server.requests.single.query.containsKey('level'), isFalse);
        expect(server.requests.single.query['page'], ['3']);
        expect(server.requests.single.query['pageSize'], ['20']);
      });

      test(
        'an event gives its time, level, source, message and exception',
        () async {
          final raw = _page(version, 'log?error');
          final record =
              (raw['records']! as List<Object?>).first! as Map<String, Object?>;

          final page = await ok(
            _reports(Harness(server: _Server(version)))
                .events(atLeast: ServerLogLevel.error),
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
        final page = await ok(
          _reports(Harness(server: _Server(version))).events(),
        );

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

        final page = await ok(_reports(Harness(server: server)).events());

        expect(
          page.entries.map((entry) => entry.level),
          everyElement(ServerLogLevel.unknown),
        );
      });

      test('a page whose records are not a list is malformed', () async {
        final server = _Server(version)
          ..alter = (stem) => {'page': 1, 'records': 'none'};

        expect(
          await failureOf(_reports(Harness(server: server)).events()),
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

            final page = await ok(_reports(Harness(server: server)).events());

            expect(page.entries, isEmpty);
            expect(page.total, 0);
          }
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

          final updates = await ok(_reports(Harness(server: server)).updates());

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

          final updates = await ok(_reports(Harness(server: server)).updates());

          expect(
            updates.map((update) => update.installable),
            everyElement(isNull),
          );
          expect(updateAvailability(updates), UpdateAvailability.available);
        },
      );

      test('a task without a name is malformed', () async {
        final server = _Server(version)
          ..alter = (stem) => [
            {'id': 1, 'interval': 15},
          ];

        expect(
          await failureOf(_reports(Harness(server: server)).scheduledTasks()),
          isA<MalformedResponse>(),
        );
      });

      test('an unreachable server fails every read once', () async {
        final server = _Server(version)..goOffline();
        final reports = _reports(Harness(server: server));

        expect(await failureOf(reports.scheduledTasks()), isA<Unreachable>());
        expect(await failureOf(reports.updates()), isA<Unreachable>());
        expect(await failureOf(reports.events()), isA<Unreachable>());
        expect(server.requests, hasLength(3));
      });
    });
  }

  test('a task with no run time keeps the others', () async {
    final server = _Server('4.0.20.3014')
      ..alter = (stem) => [
        {
          'id': 1,
          'name': 'Rss Sync',
          'interval': 0,
          'lastStartTime': '0001-01-01T00:00:00Z',
          'nextExecution': '0001-01-01T00:00:00Z',
        },
      ];

    final task = (await ok(_reports(Harness(server: server)).scheduledTasks()))
        .single;

    expect(task.interval, Duration.zero);
    expect(task.nextRun, isNull);
    expect(task.lastRun, isNull);
  });
}
