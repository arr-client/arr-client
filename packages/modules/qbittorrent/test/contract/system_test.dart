import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qbittorrent/qbittorrent_module.dart';
import 'package:qbittorrent/src/adapters/system.dart';
import 'package:qbittorrent/src/api/qbittorrent_api.dart';

import 'support.dart';

FakeHttp _server(
  String version, {
  Answer? log,
  Answer? build,
  Answer? webApi,
  Answer? appVersion,
}) => FakeHttp((request) {
  return switch (request.path) {
    'api/v2/app/version' =>
      appVersion ?? ok(fixture(version, 'app_version.txt')),
    'api/v2/app/webapiVersion' =>
      webApi ?? ok(fixture(version, 'app_webapi_version.txt')),
    'api/v2/app/buildInfo' =>
      build ??
          ok(fixture(version, 'build_info.json'), type: 'application/json'),
    'api/v2/log/main' =>
      log ?? ok(fixture(version, 'log_main.json'), type: 'application/json'),
    _ => error(const NotFound(), status: 404, body: 'Not Found'),
  };
});

QbittorrentSystem _system(FakeHttp http) =>
    QbittorrentSystem(QbittorrentApi(context(http)));

Answer _entries(int count, {String message = 'Started'}) => ok(
  jsonEncode([
    for (var id = 0; id < count; id++)
      {'id': id, 'message': message, 'timestamp': 1796992214, 'type': 1},
  ]),
  type: 'application/json',
);

void main() {
  for (final version in ['4.4.5', '5.3.1']) {
    group('qBittorrent $version', () {
      test('says its version, Web API version and libraries', () async {
        final http = _server(version);

        final status = valueOf(await _system(http).systemStatus());

        expect(status.version, version);
        final names = [for (final linked in status.linkedVersions) linked.name];
        expect(names, [
          'Web API',
          'Qt',
          'libtorrent',
          'Boost',
          'OpenSSL',
          'zlib',
        ]);
        expect(
          status.linkedVersions.first.version,
          fixture(version, 'app_webapi_version.txt'),
        );
        expect(status.osName, version == '5.3.1' ? 'linux' : isNull);
        expect(
          [for (final request in http.requests) request.path],
          [
            'api/v2/app/version',
            'api/v2/app/webapiVersion',
            'api/v2/app/buildInfo',
          ],
        );
        for (final request in http.requests) {
          expect(request.method, HttpMethod.get);
          expectNoOrigin(request);
        }
      });

      test('keeps the version when the build information is missing', () async {
        final http = _server(
          version,
          build: error(const NotFound(), status: 404, body: 'Not Found'),
        );

        final status = valueOf(await _system(http).systemStatus());

        expect(status.version, version);
        expect(status.linkedVersions.map((linked) => linked.name), ['Web API']);
      });

      test('reads the log newest first with its levels and time', () async {
        final http = _server(version);

        final page = valueOf(await _system(http).events());

        final recorded =
            jsonDecode(fixture(version, 'log_main.json')) as List<Object?>;
        expect(page.total, recorded.length);
        expect(page.truncated, isFalse);
        final ids = [for (final entry in page.entries) entry.id];
        expect(ids, [
          for (final record in recorded.reversed)
            (record! as Map<String, Object?>)['id'],
        ]);
        expect(page.entries.every((entry) => entry.time!.year == 2026), isTrue);
        expect(
          page.entries.map((entry) => entry.level).toSet(),
          containsAll([
            ServerLogLevel.info,
            ServerLogLevel.debug,
            ServerLogLevel.warn,
          ]),
        );
        expect(
          page.entries.every((entry) => entry.message.startsWith('redacted-')),
          isTrue,
        );
        final request = http.requests.single;
        expect(request.method, HttpMethod.get);
        expect(request.query, {
          'normal': ['true'],
          'info': ['true'],
          'warning': ['true'],
          'critical': ['true'],
          'last_known_id': ['-1'],
        });
        expectNoOrigin(request);
      });

      test('filters by level and pages', () async {
        final system = _system(_server(version));

        final warnings = valueOf(
          await system.events(atLeast: ServerLogLevel.warn),
        );
        final firstPage = valueOf(await system.events(pageSize: 5));
        final second = valueOf(await system.events(page: 2, pageSize: 5));
        final beyond = valueOf(await system.events(page: 99, pageSize: 5));

        expect(
          warnings.entries.every((entry) => entry.level == ServerLogLevel.warn),
          isTrue,
        );
        expect(warnings.total, greaterThan(0));
        expect(firstPage.entries, hasLength(5));
        expect(second.entries.first.id, lessThan(firstPage.entries.last.id));
        expect(beyond.entries, isEmpty);
        expect(beyond.total, firstPage.total);
      });

      test('reads one log until it is forgotten', () async {
        final http = _server(version);
        final system = _system(http);

        await system.events();
        await system.events(page: 2);
        expect(http.requests, hasLength(1));
        system.forgetEvents();
        await system.events();

        expect(http.requests, hasLength(2));
      });

      test('an empty log is an empty page', () async {
        final http = _server(
          version,
          log: ok(fixture(version, 'log_empty.json'), type: 'application/json'),
        );

        final page = valueOf(await _system(http).events());

        expect(page.entries, isEmpty);
        expect(page.total, 0);
      });
    });
  }

  test('the time is seconds on 5.x and milliseconds on 4.4', () async {
    final seconds = valueOf(await _system(_server('5.3.1')).events());
    final millis = valueOf(await _system(_server('4.4.5')).events());

    expect(seconds.entries.last.time, DateTime.utc(2026, 12, 11, 12, 30, 14));
    expect(
      millis.entries.last.time,
      DateTime.utc(2026, 12, 11, 12, 30, 14, 661),
    );
  });

  test('maps the four kinds and keeps an unknown one out of filters', () async {
    final http = _server(
      '5.3.1',
      log: ok(
        jsonEncode([
          {'id': 1, 'message': 'a', 'timestamp': 1, 'type': 1},
          {'id': 2, 'message': 'b', 'timestamp': 1, 'type': 2},
          {'id': 3, 'message': 'c', 'timestamp': 1, 'type': 4},
          {'id': 4, 'message': 'd', 'timestamp': 1, 'type': 8},
          {'id': 5, 'message': 'e', 'timestamp': 1, 'type': 16},
        ]),
        type: 'application/json',
      ),
    );
    final system = _system(http);

    final all = valueOf(await system.events());
    final errors = valueOf(await system.events(atLeast: ServerLogLevel.error));

    expect(
      {for (final entry in all.entries) entry.id: entry.level},
      {
        1: ServerLogLevel.info,
        2: ServerLogLevel.debug,
        3: ServerLogLevel.warn,
        4: ServerLogLevel.error,
        5: ServerLogLevel.unknown,
      },
    );
    expect([for (final entry in errors.entries) entry.id], [4]);
  });

  test('keeps the newest two thousand and says it cut', () async {
    final page = valueOf(
      await _system(_server('5.3.1', log: _entries(2500)))
          .events(pageSize: 5000),
    );

    expect(page.entries, hasLength(2000));
    expect(page.entries.first.id, 2499);
    expect(page.entries.last.id, 500);
    expect(page.truncated, isTrue);
    expect(page.limit, 2000);
  });

  test('a log over a mebibyte is read and redacted', () async {
    final page = valueOf(
      await _system(
        _server(
          '5.3.1',
          log: _entries(
            12000,
            message: 'Tracker "http://t.example.org/announce?k=1" at 10.1.2.3',
          ),
        ),
      ).events(pageSize: 5),
    );

    expect(page.entries, hasLength(5));
    expect(page.total, 2000);
    for (final entry in page.entries) {
      expect(entry.message, 'Tracker [redacted] at [redacted]');
    }
  });

  test('a log that is not a list is malformed', () async {
    for (final body in ['{"a":1}', '[1]', 'nope', '[{"id":1,"message":3', '']) {
      final http = _server('5.3.1', log: ok(body, type: 'application/json'));

      expect(
        failureOf(await _system(http).events()),
        isA<MalformedResponse>(),
        reason: body,
      );
    }
  });

  test('a page from a proxy and a refused read are failures', () async {
    final proxied = _server('5.3.1', log: ok('<html>Sign in</html>'));
    final refused = _server(
      '5.3.1',
      log: error(const AuthFailed(), status: 403, body: 'Forbidden'),
    );

    expect(
      failureOf(await _system(proxied).events()),
      isA<ProxyInterception>(),
    );
    expect(failureOf(await _system(refused).events()), isA<AuthFailed>());
  });

  test('a refused version read is a failure of the status', () async {
    final refused = _server(
      '5.3.1',
      appVersion: error(const Forbidden(), status: 403, body: 'Forbidden'),
    );
    final badVersion = _server('5.3.1', appVersion: ok('hello'));
    final webApiRefused = _server(
      '5.3.1',
      webApi: error(const Forbidden(), status: 403, body: 'Forbidden'),
    );

    expect(failureOf(await _system(refused).systemStatus()), isA<Forbidden>());
    expect(
      failureOf(await _system(badVersion).systemStatus()),
      isA<MalformedResponse>(),
    );
    expect(
      failureOf(await _system(webApiRefused).systemStatus()),
      isA<Forbidden>(),
    );
  });

  test(
    'a build answer that is not an object leaves the libraries out',
    () async {
      for (final body in ['[]', 'x', '{"qt":"<script>","zlib":3}']) {
        final status = valueOf(
          await _system(
            _server('5.3.1', build: ok(body, type: 'application/json')),
          ).systemStatus(),
        );

        expect(status.linkedVersions.map((linked) => linked.name), ['Web API']);
      }
    },
  );

  test('the module offers the system pages and nothing that changes', () {
    final module = QbittorrentModule();
    final system = module.capability<HealthProvider>(context(_server('5.3.1')));

    expect(system, isA<SystemReports>());
    expect(system, isA<EventsMemory>());
    expect((system! as SystemReports).providesTasks, isFalse);
    expect((system as SystemReports).providesUpdates, isFalse);
    expect(
      module.capabilitiesFor(
        const ProbeResult(product: 'qBittorrent', version: '5.3.1'),
        null,
      ),
      contains(CapabilityKind.health),
    );
  });
}
