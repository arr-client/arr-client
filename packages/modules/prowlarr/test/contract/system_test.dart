import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _key = '0123456789abcdef0123456789abcdef';

FakeProwlarr _server() => FakeProwlarr()
  ..routes['GET command'] = jsonAnswer(fixture('command_list'))
  ..routes['GET system/task'] = jsonAnswer(fixture('system_task'))
  ..routes['GET update'] = jsonAnswer(fixture('update_list'));

SystemReports _reports(FakeProwlarr server) =>
    Harness(server: server).health as SystemReports;

Map<String, Object?> _logWith(List<Map<String, Object?>> records) => {
  ...(fixture('log_info')! as Map<String, Object?>),
  'records': records,
  'totalRecords': records.length,
};

void main() {
  test('the status gives every fact the screen shows', () async {
    final server = _server();
    final raw = (fixture('system_status')! as Map<String, Object?>);

    final status = await succeed(_reports(server).systemStatus());

    expect(server.sent, ['GET system/status']);
    expect(server.requests.single.query, isEmpty);
    expect(status.version, raw['version']);
    expect(status.version, '3.1.0.5799');
    expect(status.branch, raw['branch']);
    expect(status.buildTime, DateTime.parse(raw['buildTime']! as String));
    expect(status.startTime, DateTime.parse(raw['startTime']! as String));
    expect(status.appDataPath, raw['appData']);
    expect(status.databaseType, raw['databaseType']);
    expect(status.isDocker, raw['isDocker']);
  });

  test('a status without a version is malformed', () async {
    final server = _server();
    final raw = {...(fixture('system_status')! as Map<String, Object?>)}
      ..remove('version');
    server.routes['GET system/status'] = jsonAnswer(raw);

    expect(
      await failureOf(_reports(server).systemStatus()),
      isA<MalformedResponse>(),
    );
  });

  test('there are no root folders and none are asked for', () async {
    final server = _server();
    final reports = _reports(server);

    expect(reports.providesRootFolders, isFalse);
    expect(reports.providesDiskSpace, isFalse);
    expect(await succeed(reports.rootFolders()), isEmpty);
    expect(await succeed(reports.diskSpace()), isEmpty);
    expect(server.requests, isEmpty);
  });

  test('a command gives its id, name, label, state and times', () async {
    final server = _server();
    final raw = records(fixture('command_list'));

    final tasks = await succeed(_reports(server).tasks());

    expect(server.sent, ['GET command']);
    expect(server.requests.single.query, isEmpty);
    expect(tasks, hasLength(raw.length));
    for (final (index, task) in tasks.indexed) {
      expect(task.id, raw[index]['id']);
      expect(task.name, raw[index]['name']);
      expect(task.label, raw[index]['commandName']);
      expect(task.status.name, raw[index]['status']);
      expect(task.queued, DateTime.parse(raw[index]['queued']! as String));
    }
  });

  test('a scheduled task gives its name, interval and times', () async {
    final server = _server();
    final raw = records(fixture('system_task'));

    final tasks = await succeed(_reports(server).scheduledTasks());

    expect(server.sent, ['GET system/task']);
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
    final never = [
      for (final (index, task) in tasks.indexed)
        if ((raw[index]['lastStartTime']! as String).startsWith('0001')) task,
    ];
    expect(never, isNotEmpty);
    for (final task in never) {
      expect(task.hasRun, isFalse);
      expect(task.lastRun, isNull);
      expect(task.lastDuration, isNull);
    }
    expect(tasks.where((task) => task.hasRun), isNotEmpty);
  });

  test('the updates give version, state, date and changes', () async {
    final server = _server();
    final raw = records(fixture('update_list'));

    final updates = await succeed(_reports(server).updates());

    expect(server.sent, ['GET update']);
    expect(updates, hasLength(raw.length));
    for (final (index, update) in updates.indexed) {
      final changes = raw[index]['changes']! as Map<String, Object?>;
      expect(update.version, raw[index]['version']);
      expect(update.installed, raw[index]['installed']);
      expect(update.latest, raw[index]['latest']);
      expect(update.installable, raw[index]['installable']);
      expect(update.added, changes['new']);
      expect(update.fixed, changes['fixed']);
    }
    expect(updateAvailability(updates), UpdateAvailability.upToDate);
  });

  test('the events request asks for one page, newest first', () async {
    final server = _server();
    server.routes['GET log'] = jsonAnswer(fixture('log_warn'));

    final page = await succeed(
      _reports(server).events(atLeast: ServerLogLevel.warn),
    );

    expect(server.sent, ['GET log']);
    expect(server.requests.single.query, {
      'page': ['1'],
      'pageSize': ['50'],
      'sortKey': ['time'],
      'sortDirection': ['descending'],
      'level': ['warn'],
    });
    final raw = records(
      (fixture('log_warn')! as Map<String, Object?>)['records'],
    );
    expect(page.entries, hasLength(raw.length));
    expect(page.entries.single.level, ServerLogLevel.fatal);
    expect(page.entries.single.logger, raw.single['logger']);
    expect(page.total, 1);
  });

  test('no level asks for every level', () async {
    final server = _server();
    server.routes['GET log'] = jsonAnswer(fixture('log_info'));

    await succeed(_reports(server).events(page: 3, pageSize: 20));

    expect(server.requests.single.query.containsKey('level'), isFalse);
    expect(server.requests.single.query['page'], ['3']);
    expect(server.requests.single.query['pageSize'], ['20']);
  });

  test('a log line is shown without keys or addresses with keys', () async {
    final server = _server();
    server.routes['GET log'] = jsonAnswer(
      _logWith([
        {
          'id': 1,
          'level': 'error',
          'time': '2026-12-09T14:46:36Z',
          'logger': 'Indexer',
          'message':
              'Request failed: https://tracker.test/api?apikey=$_key&t=search',
          'exception':
              'HttpException: GET http://tracker.test/rss?passkey=$_key '
              'with X-Api-Key: $_key',
          'exceptionType': 'System.Net.Http.HttpRequestException',
        },
        {
          'id': 2,
          'level': 'info',
          'time': '2026-12-09T14:46:35Z',
          'logger': 'Indexer',
          'message': 'Searched Sintel on 3 indexers',
        },
      ]),
    );

    final page = await succeed(_reports(server).events());

    final shown = [
      for (final entry in page.entries) ...[entry.message, ?entry.exception],
    ].join('\n');
    expect(shown, isNot(contains(_key)));
    expect(shown, isNot(contains('apikey=')));
    expect(shown, isNot(contains('passkey=')));
    expect(page.entries.first.message, startsWith('Request failed: https://'));
    expect(page.entries.last.message, 'Searched Sintel on 3 indexers');
  });

  test('a failure is passed on, asking once', () async {
    const failure = Unreachable();
    final server = _server()..down = failedAnswer(failure);
    final reports = _reports(server);

    expect(await failureOf(reports.scheduledTasks()), same(failure));
    expect(server.requests, hasLength(1));
  });

  test('every system read is a bare read', () async {
    final server = _server();
    server.routes['GET log'] = jsonAnswer(fixture('log_info'));
    final reports = _reports(server);

    await succeed(reports.systemStatus());
    await succeed(reports.tasks());
    await succeed(reports.scheduledTasks());
    await succeed(reports.updates());
    await succeed(reports.events());

    expect(server.requests.map((r) => r.method), everyElement(HttpMethod.get));
    expect(server.requests.map((r) => r.body), everyElement(isNull));
  });
}
