import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qbittorrent/qbittorrent_module.dart';

import 'support.dart';

const _gib = 1024 * 1024 * 1024;

Map<String, Object?> _state(
  String version, [
  Map<String, Object?> changes = const {},
]) => {
  ...(maindata(version, 'maindata_server_state.json')['server_state']!
      as Map<String, Object?>),
  ...changes,
};

Answer _answer(Map<String, Object?> state, {Object? torrents}) => json({
  'rid': 1,
  'full_update': true,
  'torrents': torrents ?? <String, Object?>{},
  'server_state': state,
});

class _Setup {
  _Setup(Answer Function(int rid, int call) answer) {
    var call = 0;
    http = FakeHttp((request) {
      final rid = int.parse(request.query['rid']!.single);
      return answer(rid, call++);
    });
    final instance = context(http);
    final module = QbittorrentModule();
    overview =
        module.capability<DownloadProgressProvider>(instance)!
            as TorrentClientOverview;
    health = module.capability<HealthProvider>(instance)!;
  }

  _Setup.fixed(Answer answer) : this((_, _) => answer);

  late final FakeHttp http;
  late final TorrentClientOverview overview;
  late final HealthProvider health;

  Future<ClientSummary> summary() async => valueOf(await overview.summary());

  Future<List<HealthIssue>> issues() async => valueOf(await health.health());
}

List<String> _keys(List<HealthIssue> issues) => [
  for (final issue in issues) issue.message,
];

void main() {
  group('recorded server state', () {
    test(
      '4.4.5 is connected through a firewall, with no free space shown',
      () async {
        final setup = _Setup.fixed(
          ok(
            fixture('4.4.5', 'maindata_server_state.json'),
            type: 'application/json',
          ),
        );

        final summary = await setup.summary();

        expect(summary.connection, ClientConnection.firewalled);
        expect(summary.freeSpace, isNull);
        expect(summary.ratio, isNull);
        expect(summary.downSpeed, 0);
        expect(summary.upSpeed, 0);
        expect(summary.downLimit, isNull);
        expect(summary.upLimit, isNull);
        expect(summary.allTimeDownloaded, 0);
        expect(summary.allTimeUploaded, 0);
        expect(summary.total, 0);
      },
    );

    test(
      '5.3.1 is connected and says its free space, totals and ratio',
      () async {
        final setup = _Setup.fixed(
          ok(
            fixture('5.3.1', 'maindata_server_state.json'),
            type: 'application/json',
          ),
        );

        final summary = await setup.summary();

        expect(summary.connection, ClientConnection.connected);
        expect(summary.freeSpace, 549735280640);
        expect(summary.lowSpace, isFalse);
        expect(summary.ratio, 1.24);
        expect(summary.allTimeDownloaded, 2548);
        expect(summary.allTimeUploaded, 3164);
      },
    );

    test('a redacted connection and ratio read as unknown', () async {
      final setup = _Setup.fixed(
        ok(fixture('5.3.1', 'maindata_full.json'), type: 'application/json'),
      );

      final summary = await setup.summary();

      expect(summary.connection, ClientConnection.unknown);
      expect(summary.ratio, isNull);
      expect(summary.total, 8);
    });

    test('counts the torrents by group from the same answer', () async {
      final setup = _Setup.fixed(
        ok(fixture('5.3.1', 'maindata_full.json'), type: 'application/json'),
      );

      final summary = await setup.summary();

      expect(
        summary.downloading +
            summary.completed +
            summary.stalled +
            summary.paused +
            summary.errored,
        lessThanOrEqualTo(summary.total),
      );
      expect(summary.completed, greaterThan(0));
    });

    test('raises one health warning for the firewalled 4.4.5', () async {
      final setup = _Setup.fixed(
        ok(
          fixture('4.4.5', 'maindata_server_state.json'),
          type: 'application/json',
        ),
      );

      final issues = await setup.issues();

      expect(_keys(issues), ['TorrentClientFirewalledMessage']);
      expect(issues.single.level, HealthLevel.warning);
      expect(issues.single.messageKey, 'TorrentClientFirewalledMessage');
      expect(valueOf(await setup.health.diskSpace()), isEmpty);
    });

    test('raises no health warning for the connected 5.3.1', () async {
      final setup = _Setup.fixed(
        ok(
          fixture('5.3.1', 'maindata_server_state.json'),
          type: 'application/json',
        ),
      );

      expect(await setup.issues(), isEmpty);
      final disks = valueOf(await setup.health.diskSpace());
      expect(disks.single.free, 549735280640);
      expect(disks.single.total, 0);
    });
  });

  group('server state fields', () {
    test('reads speeds and limits, and drops a limit of zero', () async {
      final setup = _Setup.fixed(
        _answer(
          _state('5.3.1', {
            'dl_info_speed': 1500000,
            'up_info_speed': 250000,
            'dl_rate_limit': 2000000,
            'up_rate_limit': 0,
          }),
        ),
      );

      final summary = await setup.summary();

      expect(summary.downSpeed, 1500000);
      expect(summary.upSpeed, 250000);
      expect(summary.downLimit, 2000000);
      expect(summary.upLimit, isNull);
    });

    test('reads a negative or wrong typed number as nothing', () async {
      final setup = _Setup.fixed(
        _answer(
          _state('5.3.1', {
            'dl_info_speed': -5,
            'up_info_speed': 'fast',
            'free_space_on_disk': -1,
            'alltime_dl': 'x',
            'global_ratio': 'NaN',
          }),
        ),
      );

      final summary = await setup.summary();

      expect(summary.downSpeed, 0);
      expect(summary.upSpeed, 0);
      expect(summary.freeSpace, isNull);
      expect(summary.allTimeDownloaded, isNull);
      expect(summary.ratio, isNull);
    });

    test('reads a name it does not know as an unknown connection', () async {
      final setup = _Setup.fixed(
        _answer(_state('5.3.1', {'connection_status': 'sideways'})),
      );

      expect((await setup.summary()).connection, ClientConnection.unknown);
      expect(await setup.issues(), isEmpty);
    });

    test('an answer without a server state reads as nothing known', () async {
      final setup = _Setup.fixed(
        json({'rid': 1, 'full_update': true, 'torrents': <String, Object?>{}}),
      );

      final summary = await setup.summary();

      expect(summary.connection, ClientConnection.unknown);
      expect(summary.freeSpace, isNull);
      expect(summary.downSpeed, 0);
    });
  });

  group('health', () {
    test('warns when disconnected', () async {
      final setup = _Setup.fixed(
        _answer(_state('5.3.1', {'connection_status': 'disconnected'})),
      );

      final issues = await setup.issues();

      expect(_keys(issues), ['TorrentClientDisconnectedMessage']);
      expect(issues.single.level, HealthLevel.warning);
    });

    test('warns when free space is under 5 GiB, not at 5 GiB', () async {
      final low = _Setup.fixed(
        _answer(_state('5.3.1', {'free_space_on_disk': 5 * _gib - 1})),
      );
      final enough = _Setup.fixed(
        _answer(_state('5.3.1', {'free_space_on_disk': 5 * _gib})),
      );

      expect(_keys(await low.issues()), ['TorrentClientDiskSpaceLowMessage']);
      expect((await low.summary()).lowSpace, isTrue);
      expect(await enough.issues(), isEmpty);
      expect((await enough.summary()).lowSpace, isFalse);
    });

    test('says no free space is low when the server does not say', () async {
      final setup = _Setup.fixed(
        _answer(_state('5.3.1', {'free_space_on_disk': -1})),
      );

      expect(await setup.issues(), isEmpty);
      expect(valueOf(await setup.health.diskSpace()), isEmpty);
    });

    test('offers disk space and no notification source', () {
      final setup = _Setup.fixed(_answer(_state('5.3.1')));

      expect(setup.health.providesDiskSpace, isTrue);
      expect(setup.health, isNot(isA<SystemReports>()));
    });

    test('fails the way the read fails', () async {
      final setup = _Setup.fixed(error(const Unreachable()));

      expect(failureOf(await setup.health.health()), isA<Unreachable>());
      expect(failureOf(await setup.health.diskSpace()), isA<Unreachable>());
      expect(failureOf(await setup.overview.summary()), isA<Unreachable>());
    });

    test('fails on an answer that cannot be read', () async {
      final setup = _Setup.fixed(ok('not json'));

      expect(
        failureOf(await setup.overview.summary()),
        isA<MalformedResponse>(),
      );
    });
  });

  group('the shared feed', () {
    test('summary, health and disk space cost one request', () async {
      final setup = _Setup.fixed(_answer(_state('5.3.1')));

      await Future.wait([
        setup.overview.summary(),
        setup.health.health(),
        setup.health.diskSpace(),
        setup.overview.progress(),
      ]);

      expect(setup.http.requests, hasLength(1));
      final request = setup.http.requests.single;
      expect(request.method, HttpMethod.get);
      expect(request.path, 'api/v2/sync/maindata');
    });

    test(
      'a partial answer changes the fields it carries and keeps the rest',
      () async {
        final setup = _Setup((rid, call) {
          if (rid == 0) return _answer(_state('5.3.1', {'dl_info_speed': 10}));
          return json({
            'rid': 2,
            'server_state': {
              'dl_info_speed': 777,
              'connection_status': 'disconnected',
            },
          });
        });

        final first = await setup.summary();
        final second = await setup.summary();

        expect(first.downSpeed, 10);
        expect(first.connection, ClientConnection.connected);
        expect(second.downSpeed, 777);
        expect(second.connection, ClientConnection.disconnected);
        expect(second.freeSpace, 549735280640);
        expect(second.ratio, 1.24);
        expect(setup.http.requests.map((r) => r.query['rid']!.single), [
          '0',
          '1',
        ]);
      },
    );

    test('a full update drops the fields it does not carry', () async {
      final setup = _Setup((rid, call) {
        if (call == 0) return _answer(_state('5.3.1'));
        return json({
          'rid': 3,
          'full_update': true,
          'torrents': <String, Object?>{},
          'server_state': {'dl_info_speed': 4},
        });
      });

      await setup.summary();
      final second = await setup.summary();

      expect(second.downSpeed, 4);
      expect(second.connection, ClientConnection.unknown);
      expect(second.freeSpace, isNull);
    });

    test('makes no request but reads of sync/maindata', () async {
      final setup = _Setup.fixed(_answer(_state('5.3.1')));

      await setup.summary();
      await setup.issues();

      for (final request in setup.http.requests) {
        expect(request.method, HttpMethod.get);
        expect(request.path, 'api/v2/sync/maindata');
        expect(request.body, isNull);
      }
      expect(setup.http.requests, hasLength(2));
    });
  });
}
