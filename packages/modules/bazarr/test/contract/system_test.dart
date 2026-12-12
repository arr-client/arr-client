import 'dart:async';
import 'dart:math';

import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _password = 'PASSWORD0123456789abcdef';
const _apiKey = 'APIKEY0123456789abcdef';
const _user = 'USER0123456789abcdef';
const _host = 'secret-host.example.com';
const _folder = '/srv/private-media/Some Show/Season 1';
final _secret = RegExp(
  '$_password|$_apiKey|$_user|secret-host|private-media|10\\.20\\.30\\.40',
);

class _Logger implements Logger {
  final lines = <String>[];

  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) => lines.add('$message $error');
}

class _Run {
  _Run(String version, {FakeBazarr? server})
    : harness = Harness(version, server) {
    final base = harness.context;
    reports =
        BazarrModule().capability<HealthProvider>(
              InstanceContext(
                instance: base.instance,
                http: base.http,
                artwork: base.artwork,
                navigator: base.navigator,
                cache: harness.cache,
                logger: logger,
              ),
            )!
            as SystemReports;
  }

  final Harness harness;
  final logger = _Logger();
  late final SystemReports reports;

  FakeBazarr get server => harness.server;
}

FakeBazarr _server(String version) {
  final server = FakeBazarr(version);
  for (final (route, name) in const [
    ('GET system/tasks', 'system_tasks'),
    ('GET system/releases', 'system_releases'),
    ('GET system/logs', 'system_logs'),
  ]) {
    server.routes[route] = jsonAnswer(fixture(name, version));
  }
  server.routes['GET system/health'] = jsonAnswer(fixture('system_health'));
  server.routes['GET system/jobs'] = version == latest
      ? jsonAnswer(fixture('system_jobs'))
      : textAnswer('<!doctype html><title>Bazarr</title>');
  return server;
}

_Run _run([String version = latest]) => _Run(version, server: _server(version));

List<Map<String, Object?>> _logs(String version) =>
    records('system_logs', version);

Map<String, Object?> _logWith(List<Map<String, Object?>> entries) => {
  'data': entries,
};

Map<String, Object?> _entry(
  String type,
  String message, {
  String? exception,
  String timestamp = '2026-12-10 07:06:37',
}) => {
  'timestamp': timestamp,
  'type': type,
  'message': message,
  'exception': exception,
};

Future<List<String>> _printed(Future<void> Function() body) async {
  final lines = <String>[];
  final before = debugPrint;
  debugPrint = (message, {wrapWidth}) => lines.add('$message');
  try {
    await runZoned(
      body,
      zoneSpecification: ZoneSpecification(
        print: (self, parent, zone, line) => lines.add(line),
      ),
    );
  } finally {
    debugPrint = before;
  }
  return lines;
}

void main() {
  for (final version in versions) {
    group('Bazarr $version', () {
      test('is offered as the shared status, tasks, updates and logs', () {
        final module = BazarrModule();
        final run = _run(version);

        expect(
          module.capabilitiesFor(
            ProbeResult(product: 'Bazarr', version: version),
            null,
          ),
          contains(CapabilityKind.health),
        );
        expect(run.reports.providesRootFolders, isFalse);
        expect(run.reports.providesTasks, isTrue);
        expect(run.reports.providesUpdates, isTrue);
        expect(run.reports.providesDiskSpace, isFalse);
      });

      test('the status gives versions, time zone and start time', () async {
        final run = _run(version);
        final raw =
            fixture('system_status', version)['data']! as Map<String, Object?>;

        final status = await succeed(run.reports.systemStatus());

        expect(run.server.sent, ['GET system/status']);
        expect(run.server.requests.single.query, isEmpty);
        expect(status.version, version);
        expect(status.runtimeName, 'Python');
        expect(status.runtimeVersion, raw['python_version']);
        expect(status.osName, raw['operating_system']);
        expect(status.timeZone, raw['timezone']);
        expect(status.appDataPath, isNull);
        expect(status.startupPath, isNull);
        expect(status.packageVersion, raw['package_version']);
        expect(status.databaseType, raw['database_engine']);
        expect(
          status.startTime,
          DateTime.fromMillisecondsSinceEpoch(
            ((raw['start_time']! as double) * 1000).round(),
            isUtc: true,
          ),
        );
        expect(
          [for (final linked in status.linkedVersions) linked.name],
          ['Sonarr', 'Radarr'],
        );
        expect(
          [for (final linked in status.linkedVersions) linked.version],
          [raw['sonarr_version'], raw['radarr_version']],
        );
      });

      test('the status leaves out a companion Bazarr does not know', () async {
        final run = _run(version);
        final raw =
            fixture('system_status', version)['data']! as Map<String, Object?>;
        run.server.routes['GET system/status'] = jsonAnswer({
          'data': {...raw, 'sonarr_version': 'unknown', 'radarr_version': ''},
        });

        final status = await succeed(run.reports.systemStatus());

        expect(status.linkedVersions, isEmpty);
      });

      test('the scheduled tasks give name, interval and next run', () async {
        final run = _run(version);
        final raw = records('system_tasks', version);

        final tasks = await succeed(run.reports.scheduledTasks());

        expect(run.server.sent, ['GET system/tasks']);
        expect(run.server.requests.single.query, isEmpty);
        expect(tasks, hasLength(raw.length));
        for (final (index, task) in tasks.indexed) {
          expect(task.name, raw[index]['name']);
          expect(task.command, raw[index]['job_id']);
          expect(task.intervalText, raw[index]['interval']);
          expect(task.nextRunText, raw[index]['next_run_time']);
          expect(task.running, raw[index]['job_running']);
          expect(task.interval, Duration.zero);
          expect(task.nextRun, isNull);
          expect(task.lastRun, isNull);
        }
        expect(tasks.map((task) => task.id).toSet(), hasLength(tasks.length));
      });

      test('the releases give version, state, date and changes', () async {
        final run = _run(version);
        final raw = records('system_releases', version);

        final updates = await succeed(run.reports.updates());

        final listed = raw.any((release) => release['current'] == true);
        expect(run.server.sent, [
          'GET system/releases',
          if (!listed) 'GET system/status',
        ]);
        expect(run.server.requests.first.query, isEmpty);
        expect(updates, hasLength(raw.length + (listed ? 0 : 1)));
        for (final (index, update) in updates.take(raw.length).indexed) {
          expect(update.version, raw[index]['name']);
          expect(update.installed, raw[index]['current']);
          expect(update.latest, index == 0);
          expect(
            update.releasedAt,
            DateTime.parse('${raw[index]['date']}').toUtc(),
          );
          expect(
            update.added.length + update.fixed.length,
            min(40, (raw[index]['body']! as List<Object?>).length),
          );
        }
        expect(updates.where((update) => update.latest), hasLength(1));
      });

      test('an error line comes with its exception and no address', () async {
        final run = _run(version);
        final raw = _logs(version);

        final page = await succeed(
          run.reports.events(atLeast: ServerLogLevel.error),
        );

        expect(run.server.sent, ['GET system/logs']);
        expect(run.server.requests.single.query, isEmpty);
        final errors = [
          for (final record in raw)
            if (record['type'] == 'ERROR') record,
        ];
        expect(errors, isNotEmpty);
        expect(page.entries, hasLength(errors.length));
        expect(page.total, errors.length);
        for (final entry in page.entries) {
          expect(entry.level, ServerLogLevel.error);
          expect(entry.message, isNotEmpty);
          expect(entry.exception, isNotNull);
          expect(entry.timeText, matches(RegExp(r'^\d{4}-\d\d-\d\d \d\d:')));
          expect(entry.time, isNull);
        }
      });

      test(
        'no level reads every line, newest first, one page at a time',
        () async {
          final run = _run(version);
          final raw = _logs(version);

          final first = await succeed(run.reports.events(pageSize: 3));
          final second = await succeed(
            run.reports.events(page: 2, pageSize: 3),
          );
          final past = await succeed(run.reports.events(page: 99, pageSize: 3));

          expect(first.total, raw.length);
          expect(first.entries, hasLength(3));
          expect(second.entries, hasLength(min(3, raw.length - 3)));
          expect(
            [...first.entries, ...second.entries].map((entry) => entry.id),
            everyElement(isNonNegative),
          );
          expect(
            {...first.entries, ...second.entries}.map((entry) => entry.id),
            hasLength(first.entries.length + second.entries.length),
          );
          expect(past.entries, isEmpty);
          expect(past.total, raw.length);
          expect(first.entries.first.timeText, raw.first['timestamp']);
          expect(first.entries.first.level, ServerLogLevel.error);
          expect(
            first.entries.map((entry) => entry.level).toSet(),
            isNot(contains(ServerLogLevel.unknown)),
          );
        },
      );

      test('reads only, with no query, however much it is asked', () async {
        final run = _run(version);

        await succeed(run.reports.systemStatus());
        await succeed(run.reports.scheduledTasks());
        await succeed(run.reports.tasks());
        await succeed(run.reports.updates());
        await succeed(run.reports.events());
        await succeed(run.reports.health());
        await succeed(run.reports.rootFolders());
        await succeed(run.reports.diskSpace());

        expect(run.server.requests.map((request) => request.method), {
          HttpMethod.get,
        });
        expect(run.server.requests.map((request) => request.body), [
          for (final _ in run.server.requests) isNull,
        ]);
        expect(run.server.requests.every((r) => r.query.isEmpty), isTrue);
        expect(run.server.sent.toSet(), {
          'GET system/status',
          'GET system/tasks',
          'GET system/jobs',
          'GET system/releases',
          'GET system/logs',
          'GET system/health',
        });
      });
    });
  }

  group('jobs', () {
    test(
      '1.6.2: pending jobs are queued, a finished one is complete',
      () async {
        final run = _run();
        final raw = records('system_jobs');

        final jobs = await succeed(run.reports.tasks());

        expect(run.server.sent, ['GET system/jobs']);
        expect(run.server.requests.single.query, isEmpty);
        expect(jobs.map((job) => job.id), raw.map((job) => job['job_id']));
        expect(jobs.map((job) => job.name), raw.map((job) => job['job_name']));
        expect(jobs.map((job) => job.status), [
          CommandStatus.queued,
          CommandStatus.queued,
          CommandStatus.completed,
        ]);
        expect(jobs.where((job) => job.isRunning), hasLength(2));
        expect(
          jobs.first.queued,
          DateTime.utc(2026, 12, 10, 7, 6, 48, 586, 571),
        );
        expect(jobs.first.started, isNull);
        expect(jobs.first.progress, isNull);
      },
    );

    test('1.6.2: a failed job, as recorded, is a finished one', () async {
      final run = _run();
      final raw = records('system_jobs_failed');
      run.server.routes['GET system/jobs'] = jsonAnswer(
        fixture('system_jobs_failed'),
      );

      final jobs = await succeed(run.reports.tasks());

      expect(run.server.sent, ['GET system/jobs']);
      expect(run.server.requests.single.query, isEmpty);
      expect(jobs.map((job) => job.name), raw.map((job) => job['job_name']));
      final failed = jobs.first;
      expect(failed.name, 'Searching ZZ for Throwaway Movie');
      expect(failed.status, CommandStatus.failed);
      expect(failed.isFinished, isTrue);
      expect(failed.isRunning, isFalse);
      expect(failed.ended, DateTime.utc(2026, 12, 10, 15, 2, 34, 628, 620));
      expect(failed.queued, isNull);
      expect(failed.started, isNull);
      expect(failed.detail, isNull);
      expect(jobs.skip(1).map((job) => job.status), [
        for (final _ in jobs.skip(1)) CommandStatus.completed,
      ]);
      expect(jobs.every((job) => job.isFinished), isTrue);
      expect(run.server.requests.map((r) => r.method), {HttpMethod.get});
    });

    test('a queued or running job is not a finished one', () async {
      final run = _run();

      final jobs = await succeed(run.reports.tasks());

      expect(jobs.where((job) => job.isFinished).map((job) => job.status), [
        CommandStatus.completed,
      ]);
      expect(jobs.where((job) => job.isRunning).map((job) => job.isFinished), [
        false,
        false,
      ]);
    });

    test('a failed job keeps its message, redacted; a done one has none', () async {
      final run = _run();
      final raw = records('system_jobs_failed');
      run.server.routes['GET system/jobs'] = jsonAnswer({
        'data': [
          {
            ...raw.first,
            'job_name': 'Searching EN for $_folder/movie.mkv token=$_apiKey',
            'progress_message':
                "Movie path doesn't exists: $_folder/movie.mkv password=$_password",
          },
          {...raw[1], 'progress_message': 'Series 3 of 4'},
        ],
      });

      final jobs = await succeed(run.reports.tasks());

      expect(jobs.first.detail, contains('exists'));
      expect(jobs.first.detail, isNot(matches(_secret)));
      expect(jobs.first.name, isNot(matches(_secret)));
      expect(jobs.first.detail, isNot(contains(_folder)));
      expect(jobs.last.detail, isNull);
    });

    test('a running job has a start, a progress and a message', () async {
      final run = _run();
      final raw = records('system_jobs');
      run.server.routes['GET system/jobs'] = jsonAnswer({
        'data': [
          {
            ...raw.first,
            'status': 'running',
            'progress_value': 30,
            'progress_max': 120,
            'progress_message': 'Series 30 of 120',
          },
          {...raw[1], 'status': 'failed'},
          {...raw[2], 'status': 'surprising'},
        ],
      });

      final jobs = await succeed(run.reports.tasks());

      expect(jobs.first.status, CommandStatus.started);
      expect(
        jobs.first.started,
        DateTime.utc(2026, 12, 10, 7, 6, 48, 586, 571),
      );
      expect(jobs.first.queued, isNull);
      expect(jobs.first.progress, 0.25);
      expect(jobs.first.detail, 'Series 30 of 120');
      expect(jobs[1].status, CommandStatus.failed);
      expect(jobs[1].isRunning, isFalse);
      expect(jobs[2].status, CommandStatus.unknown);
    });

    test('progress stays between nothing and all, or is not shown', () async {
      final run = _run();
      final raw = records('system_jobs').first;
      Future<ServerTask> read(Map<String, Object?> change) async {
        run.server.routes['GET system/jobs'] = jsonAnswer({
          'data': [
            {...raw, 'status': 'running', ...change},
          ],
        });
        return (await succeed(run.reports.tasks())).single;
      }

      expect(
        (await read({'progress_value': 9, 'progress_max': 3})).progress,
        1,
      );
      expect(
        (await read({'progress_value': -2, 'progress_max': 3})).progress,
        0,
      );
      expect(
        (await read({'progress_value': 2, 'progress_max': 0})).progress,
        isNull,
      );
      expect(
        (await read({'is_progress': false, 'progress_max': 3})).progress,
        isNull,
      );
      expect(
        (await read({'progress_max': 3, 'progress_value': null})).progress,
        0,
      );
    });

    test('a job message is redacted and cut to a line', () async {
      final run = _run();
      final raw = records('system_jobs').first;
      run.server.routes['GET system/jobs'] = jsonAnswer({
        'data': [
          {
            ...raw,
            'status': 'running',
            'progress_message':
                'Syncing $_folder/ep.mkv password=$_password ${'x' * 500}\nline',
          },
        ],
      });

      final job = (await succeed(run.reports.tasks())).single;

      expect(job.detail, isNot(matches(_secret)));
      expect(job.detail, isNot(contains('\n')));
      expect(job.detail!.runes.length, lessThanOrEqualTo(201));
    });

    test('1.5.0 has no jobs: its web page answer is an empty list', () async {
      final run = _run('1.5.0');

      expect(await succeed(run.reports.tasks()), isEmpty);
      expect(run.server.sent, ['GET system/jobs']);
    });

    test(
      'a missing jobs route is an empty list, nothing else is hidden',
      () async {
        final run = _run();
        run.server.routes['GET system/jobs'] = failedAnswer(
          const NotFound(),
          status: 404,
        );
        expect(await succeed(run.reports.tasks()), isEmpty);

        run.server.routes['GET system/jobs'] = failedAnswer(
          const AuthFailed(),
          status: 401,
        );
        expect(await failureOf(run.reports.tasks()), isA<AuthFailed>());

        run.server.routes['GET system/jobs'] = textAnswer('[1, 2');
        expect(await failureOf(run.reports.tasks()), isA<MalformedResponse>());

        run.server.routes['GET system/jobs'] = jsonAnswer({'data': 'nope'});
        expect(await failureOf(run.reports.tasks()), isA<MalformedResponse>());
      },
    );

    test('a list of more than two hundred jobs is cut', () async {
      final run = _run();
      final raw = records('system_jobs').first;
      run.server.routes['GET system/jobs'] = jsonAnswer({
        'data': [
          for (var i = 0; i < 300; i++) {...raw, 'job_id': i},
        ],
      });

      expect(await succeed(run.reports.tasks()), hasLength(200));
    });
  });

  group('tasks', () {
    test(
      'a task that is running says so, and "Never" and "None" are no text',
      () async {
        final run = _run();
        final raw = records('system_tasks');
        run.server.routes['GET system/tasks'] = jsonAnswer({
          'data': [
            {...raw.first, 'job_running': true},
            {...raw[1], 'job_running': false, 'next_run_time': 'Never'},
            {...raw[2], 'interval': 'None'},
            {...raw[3], 'job_running': 'yes'},
          ],
        });

        final tasks = await succeed(run.reports.scheduledTasks());

        expect(tasks[0].running, isTrue);
        expect(tasks[1].running, isFalse);
        expect(tasks[1].nextRunText, isNull);
        expect(tasks[2].intervalText, isNull);
        expect(tasks[3].running, isFalse);
      },
    );

    test('a task without a name is a malformed answer', () async {
      final run = _run();
      run.server.routes['GET system/tasks'] = jsonAnswer({
        'data': [
          {'interval': 'every 1 hour', 'job_id': 'x', 'job_running': false},
        ],
      });

      expect(
        await failureOf(run.reports.scheduledTasks()),
        isA<MalformedResponse>(),
      );
    });

    test('an answer that is not an object is malformed', () async {
      final run = _run();
      run.server.routes['GET system/tasks'] = jsonAnswer(['a']);

      expect(
        await failureOf(run.reports.scheduledTasks()),
        isA<MalformedResponse>(),
      );
    });
  });

  group('releases', () {
    test('the newest is the latest and the current one is installed', () async {
      final run = _run();

      final updates = await succeed(run.reports.updates());

      expect(updates.first.version, 'v1.6.2');
      expect(updates.first.latest, isTrue);
      expect(updates.first.installed, isTrue);
      expect(updateAvailability(updates), UpdateAvailability.upToDate);
      expect(updates.skip(1).any((update) => update.latest), isFalse);
      expect(updates.skip(1).any((update) => update.installed), isFalse);
    });

    test('1.5.0, older than every release listed, has an update', () async {
      final run = _run('1.5.0');

      final updates = await succeed(run.reports.updates());

      expect(run.server.sent, ['GET system/releases', 'GET system/status']);
      expect(updates.last.version, '1.5.0');
      expect(updates.last.installed, isTrue);
      expect(updates.where((update) => update.installed), hasLength(1));
      expect(updateAvailability(updates), UpdateAvailability.available);
    });

    test('notes lose their links, unescape their text, and are sorted', () async {
      final run = _run();
      final raw = records('system_releases').first;
      run.server.routes['GET system/releases'] = jsonAnswer({
        'data': [
          {
            ...raw,
            'body': [
              'Fixed a thing for #3607 [7448b2a](https://github.com/x/y/commit/7448b2a)',
              'Fix napiprojekt &lt;ssl&gt; &amp; more',
              'Added parsing of &quot;#&lt;number&gt;&quot; [02bae52](https://example.test/a?apikey=$_apiKey)',
              'Improved $_folder handling',
              '',
              7,
              null,
            ],
            'prerelease': true,
          },
        ],
      });

      final update = (await succeed(run.reports.updates())).single;

      expect(update.fixed, [
        'Fixed a thing for #3607 7448b2a',
        'Fix napiprojekt <ssl> & more',
      ]);
      expect(update.added, [
        'Added parsing of "#<number>" 02bae52',
        'Improved [redacted]',
      ]);
      expect(update.branch, 'prerelease');
      expect('${update.fixed}${update.added}', isNot(matches(_secret)));
      expect('${update.fixed}${update.added}', isNot(contains('http')));
    });

    test('a release is cut to twenty versions and forty notes', () async {
      final run = _run();
      final raw = records('system_releases').first;
      run.server.routes['GET system/releases'] = jsonAnswer({
        'data': [
          for (var i = 0; i < 30; i++)
            {
              ...raw,
              'name': 'v1.0.$i',
              'body': [for (var n = 0; n < 60; n++) 'Note $n ${'y' * 400}'],
            },
        ],
      });

      final updates = await succeed(run.reports.updates());

      expect(updates, hasLength(20));
      expect(updates.first.added, hasLength(40));
      expect(updates.first.added.first.runes.length, lessThanOrEqualTo(301));
    });

    test(
      'a release without a version is malformed; a bad date is none',
      () async {
        final run = _run();
        final raw = records('system_releases').first;
        run.server.routes['GET system/releases'] = jsonAnswer({
          'data': [
            {...raw, 'date': 'soon'},
          ],
        });
        expect(
          (await succeed(run.reports.updates())).single.releasedAt,
          isNull,
        );

        run.server.routes['GET system/releases'] = jsonAnswer({
          'data': [
            {...raw}..remove('name'),
          ],
        });
        expect(
          await failureOf(run.reports.updates()),
          isA<MalformedResponse>(),
        );
      },
    );

    test('no release gives an empty list, with no latest', () async {
      final run = _run();
      run.server.routes['GET system/releases'] = jsonAnswer({
        'data': <Object?>[],
      });

      final updates = await succeed(run.reports.updates());

      expect(updates, isEmpty);
      expect(updateAvailability(updates), UpdateAvailability.unknown);
    });
  });

  group('logs', () {
    test('each level of Bazarr has its place', () async {
      final run = _run();
      run.server.routes['GET system/logs'] = jsonAnswer(
        _logWith([
          _entry('CRITICAL', 'c'),
          _entry('ERROR', 'e'),
          _entry('WARNING', 'w'),
          _entry('INFO', 'i'),
          _entry('DEBUG', 'd'),
          _entry('SOMETHING', 's'),
          {'type': null, 'message': 'n', 'timestamp': 'x'},
        ]),
      );

      final all = await succeed(run.reports.events());
      expect(all.entries.map((entry) => entry.level), [
        ServerLogLevel.fatal,
        ServerLogLevel.error,
        ServerLogLevel.warn,
        ServerLogLevel.info,
        ServerLogLevel.debug,
        ServerLogLevel.unknown,
        ServerLogLevel.unknown,
      ]);

      final warn = await succeed(
        run.reports.events(atLeast: ServerLogLevel.warn),
      );
      expect(warn.entries.map((entry) => entry.message), ['c', 'e', 'w']);
      expect(warn.total, 3);

      final error = await succeed(
        run.reports.events(atLeast: ServerLogLevel.error),
      );
      expect(error.entries.map((entry) => entry.message), ['c', 'e']);

      final info = await succeed(
        run.reports.events(atLeast: ServerLogLevel.info),
      );
      expect(info.entries.map((entry) => entry.message), ['c', 'e', 'w', 'i']);
    });

    test('a time that is not a time is no time', () async {
      final run = _run();
      run.server.routes['GET system/logs'] = jsonAnswer(
        _logWith([
          _entry('INFO', 'a', timestamp: 'later, perhaps'),
          _entry('INFO', 'b', timestamp: '2026-12-10 07:06:37'),
          {'type': 'INFO', 'message': 'c'},
        ]),
      );

      final page = await succeed(run.reports.events());

      expect(page.entries.map((entry) => entry.timeText), [
        null,
        '2026-12-10 07:06:37',
        null,
      ]);
    });

    test(
      'a line has no host, address, key or path, and the exception too',
      () async {
        final run = _run();
        run.server.routes['GET system/logs'] = jsonAnswer(
          _logWith([
            _entry(
              'ERROR',
              'Provider login failed: username=$_user password=$_password '
                  'at https://$_host/api?apikey=$_apiKey and 10.20.30.40:8989 '
                  'in $_folder/episode.mkv',
              exception:
                  'Traceback (most recent call last):\\n  File '
                  '"/app/bazarr/provider.py", line 4, in login\\n'
                  '    requests.get("http://$_host:6767/x", '
                  'headers={"X-API-KEY": "$_apiKey"})\\nConnectionError: '
                  '$_host refused, password: $_password\\n'
                  'path $_folder/x.srt',
            ),
          ]),
        );

        final entry = (await succeed(run.reports.events())).entries.single;

        final shown = '${entry.message}\n${entry.exception}';
        expect(shown, isNot(matches(_secret)));
        expect(shown, isNot(contains('http')));
        expect(shown, isNot(contains('/app/')));
        expect(shown, isNot(contains('/srv/')));
        expect(entry.message, startsWith('Provider login failed'));
        expect(entry.message, contains(SecretRedactor.marker));
        expect(
          entry.exception,
          startsWith('Traceback (most recent call last):'),
        );
        expect(entry.exception, contains('ConnectionError'));
        expect(entry.exception, contains('\n'));
        expect(entry.exception, isNot(contains('\\n')));
        expect(entry.exception, isNot(contains(' ')));
      },
    );

    test(
      'an address, an IPv4, an IPv6 and a host each go on their own',
      () async {
        final run = _run();
        run.server.routes['GET system/logs'] = jsonAnswer(
          _logWith([
            _entry('ERROR', 'Cannot reach http://intranet-box:8989/api/v3 now'),
            _entry('ERROR', 'Connect to 10.20.30.40:8989 failed'),
            _entry('ERROR', 'Connect to [fe80::1]:6767 failed'),
            _entry('ERROR', 'Connect to nas.home.lan:6767 failed'),
            _entry('ERROR', 'Connect to $_host failed'),
          ]),
        );

        final messages = [
          for (final entry in (await succeed(run.reports.events())).entries)
            entry.message,
        ];

        expect(messages, [
          'Cannot reach [redacted] now',
          'Connect to [redacted] failed',
          'Connect to [redacted] failed',
          'Connect to [redacted] failed',
          'Connect to [redacted] failed',
        ]);
      },
    );

    test('a long message and a long exception are cut', () async {
      final run = _run();
      run.server.routes['GET system/logs'] = jsonAnswer(
        _logWith([
          _entry('ERROR', 'word ' * 1000, exception: 'line ' * 4000),
          _entry('INFO', 'short'),
        ]),
      );

      final entries = (await succeed(run.reports.events())).entries;

      expect(entries.first.message.runes.length, lessThanOrEqualTo(2001));
      expect(entries.first.message, endsWith('…'));
      expect(entries.first.exception!.runes.length, lessThanOrEqualTo(4001));
      expect(entries[1].message, 'short');
      expect(entries[1].exception, isNull);
    });

    test(
      'a line of nothing is empty text and an empty exception is none',
      () async {
        final run = _run();
        run.server.routes['GET system/logs'] = jsonAnswer(
          _logWith([
            _entry('INFO', '   '),
            _entry('INFO', 'x', exception: '  '),
          ]),
        );

        final entries = (await succeed(run.reports.events())).entries;

        expect(entries[0].message, '');
        expect(entries[1].exception, isNull);
      },
    );

    test('an answer that is not a list of lines is malformed', () async {
      final run = _run();
      run.server.routes['GET system/logs'] = jsonAnswer({
        'data': {'a': 1},
      });
      expect(await failureOf(run.reports.events()), isA<MalformedResponse>());

      run.server.routes['GET system/logs'] = jsonAnswer({
        'data': ['text'],
      });
      expect(await failureOf(run.reports.events()), isA<MalformedResponse>());
    });

    test(
      'the key is rejected: the failure is reported, not logged with data',
      () async {
        final run = _run();
        run.server.routes['GET system/logs'] = failedAnswer(
          const AuthFailed(),
          status: 401,
          body: 'password=$_password',
        );

        expect(await failureOf(run.reports.events()), isA<AuthFailed>());
        expect(run.logger.lines.where(_secret.hasMatch), isEmpty);
      },
    );

    test(
      'a secret in a log line reaches no log, no cache and no request',
      () async {
        final run = _run();
        run.server.routes['GET system/logs'] = jsonAnswer(
          _logWith([
            _entry(
              'ERROR',
              'Provider failed password=$_password for https://$_host/x',
              exception: 'apikey=$_apiKey\\nat $_folder',
            ),
          ]),
        );
        run.server.routes['GET system/jobs'] = jsonAnswer({
          'data': [
            {
              ...records('system_jobs').first,
              'status': 'running',
              'progress_message': 'login username=$_user password=$_password',
            },
          ],
        });

        final printed = await _printed(() async {
          final page = await succeed(run.reports.events());
          final jobs = await succeed(run.reports.tasks());
          expect(
            '${page.entries.single.message}${page.entries.single.exception}',
            isNot(matches(_secret)),
          );
          expect(jobs.single.detail, isNot(matches(_secret)));
        });

        expect(run.logger.lines.where(_secret.hasMatch), isEmpty);
        expect(printed.where(_secret.hasMatch), isEmpty);
        expect(run.harness.cache.used, isEmpty);
        expect(run.harness.cache.documents, isEmpty);
        for (final request in run.server.requests) {
          expect(
            '${request.path} ${request.query} ${request.headers}',
            isNot(matches(_secret)),
          );
        }
      },
    );
  });

  group('health', () {
    test('is read from system/health, as a warning with its object', () async {
      final run = _run();
      final raw = records('system_health');

      final issues = await succeed(run.reports.health());

      expect(run.server.sent, ['GET system/health']);
      expect(issues, hasLength(raw.length));
      expect(issues.first.level, HealthLevel.warning);
    });
  });
}
