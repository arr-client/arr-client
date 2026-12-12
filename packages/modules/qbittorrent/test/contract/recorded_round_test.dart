import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qbittorrent/qbittorrent_module.dart';
import 'package:qbittorrent/src/adapters/torrent_detail_reader.dart';
import 'package:qbittorrent/src/api/qbittorrent_api.dart';
import 'package:qbittorrent/src/models/torrent_detail.dart';

import 'support.dart';

typedef _Recording = (
  String version,
  String file,
  int downloading,
  int completed,
  int stalled,
  int paused,
  int errored,
  int total,
  ClientConnection connection,
  int? freeSpace,
);

const List<_Recording> _recordings = [
  (
    '4.4.5',
    'maindata_checking.json',
    1,
    1,
    3,
    1,
    2,
    9,
    ClientConnection.firewalled,
    null,
  ),
  (
    '4.4.5',
    'maindata_disconnected.json',
    1,
    3,
    3,
    2,
    0,
    9,
    ClientConnection.disconnected,
    null,
  ),
  (
    '4.4.5',
    'maindata_moving.json',
    1,
    1,
    3,
    1,
    2,
    9,
    ClientConnection.firewalled,
    null,
  ),
  (
    '4.4.5',
    'maindata_states.json',
    1,
    2,
    3,
    1,
    2,
    9,
    ClientConnection.firewalled,
    null,
  ),
  (
    '4.4.5',
    'maindata_stopped.json',
    1,
    2,
    3,
    1,
    2,
    9,
    ClientConnection.firewalled,
    null,
  ),
  (
    '5.0.4',
    'maindata_states.json',
    1,
    1,
    3,
    1,
    2,
    8,
    ClientConnection.firewalled,
    null,
  ),
  (
    '5.0.4',
    'maindata_stopped.json',
    1,
    1,
    3,
    1,
    2,
    8,
    ClientConnection.firewalled,
    null,
  ),
  (
    '5.1.4',
    'maindata_states.json',
    1,
    1,
    3,
    1,
    2,
    8,
    ClientConnection.firewalled,
    null,
  ),
  (
    '5.1.4',
    'maindata_stopped.json',
    1,
    1,
    3,
    1,
    2,
    8,
    ClientConnection.firewalled,
    null,
  ),
  (
    '5.3.1',
    'maindata_checking.json',
    1,
    1,
    4,
    1,
    2,
    10,
    ClientConnection.firewalled,
    508941148160,
  ),
  (
    '5.3.1',
    'maindata_disconnected.json',
    1,
    3,
    3,
    1,
    1,
    9,
    ClientConnection.disconnected,
    507961188352,
  ),
  (
    '5.3.1',
    'maindata_moving.json',
    1,
    1,
    4,
    1,
    2,
    10,
    ClientConnection.firewalled,
    508941148160,
  ),
  (
    '5.3.1',
    'maindata_states.json',
    1,
    2,
    4,
    1,
    2,
    10,
    ClientConnection.firewalled,
    512933556224,
  ),
  (
    '5.3.1',
    'maindata_stopped.json',
    1,
    2,
    4,
    1,
    2,
    10,
    ClientConnection.firewalled,
    512857206784,
  ),
];

const _hash = 'abcdef0000000000000000000000000000000001';

class _Setup {
  _Setup(String version, String file) {
    final instance = context(
      http = FakeHttp.always(
        ok(fixture(version, file), type: 'application/json'),
      ),
    );
    final module = QbittorrentModule();
    overview =
        module.capability<DownloadProgressProvider>(instance)!
            as TorrentClientOverview;
    health = module.capability<HealthProvider>(instance)!;
  }

  late final FakeHttp http;
  late final TorrentClientOverview overview;
  late final HealthProvider health;
}

class _Silent implements Logger {
  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {}
}

TorrentDetailReader _reader(String version, String name) {
  final http = FakeHttp.always(
    ok(fixture(version, name), type: 'application/json'),
  );
  return TorrentDetailReader(QbittorrentApi(context(http)), _Silent());
}

void main() {
  for (final (
        version,
        file,
        downloading,
        completed,
        stalled,
        paused,
        errored,
        total,
        connection,
        freeSpace,
      )
      in _recordings) {
    group('recorded $file of $version', () {
      test('counts every torrent in the group the screen shows', () async {
        final setup = _Setup(version, file);

        final summary = valueOf(await setup.overview.summary());

        expect(summary.downloading, downloading);
        expect(summary.completed, completed);
        expect(summary.stalled, stalled);
        expect(summary.paused, paused);
        expect(summary.errored, errored);
        expect(summary.total, total);
        expect(summary.connection, connection);
        expect(summary.freeSpace, freeSpace);
        expect(setup.http.requests.single.query, {
          'rid': ['0'],
        });
      });

      test('warns about the connection and a missing disk reading', () async {
        final setup = _Setup(version, file);

        final issues = valueOf(await setup.health.health());

        expect(
          [for (final issue in issues) issue.message],
          connection == ClientConnection.disconnected
              ? ['TorrentClientDisconnectedMessage']
              : ['TorrentClientFirewalledMessage'],
        );
      });
    });
  }

  group('the states of the recordings', () {
    test(
      'a checking torrent is checking and a moving one is processing',
      () async {
        for (final version in ['4.4.5', '5.3.1']) {
          final checking = valueOf(
            await _Setup(version, 'maindata_checking.json').overview.progress(),
          );
          final moving = valueOf(
            await _Setup(version, 'maindata_moving.json').overview.progress(),
          );

          expect(
            checking.where((row) => row.state == DownloadState.checking),
            hasLength(1),
          );
          expect(
            moving.where((row) => row.state == DownloadState.processing),
            hasLength(1),
          );
        }
      },
    );

    test('an error and a missing file are both errors', () async {
      for (final (version, file) in [
        ('4.4.5', 'maindata_states.json'),
        ('5.0.4', 'maindata_states.json'),
        ('5.1.4', 'maindata_states.json'),
        ('5.3.1', 'maindata_states.json'),
      ]) {
        final rows = valueOf(await _Setup(version, file).overview.progress());

        expect(
          rows.where((row) => row.state == DownloadState.error),
          hasLength(2),
        );
      }
    });

    test('paused and stopped read the same on every version', () async {
      for (final (version, file) in [
        ('4.4.5', 'maindata_stopped.json'),
        ('5.0.4', 'maindata_stopped.json'),
        ('5.1.4', 'maindata_stopped.json'),
        ('5.3.1', 'maindata_stopped.json'),
      ]) {
        final rows = valueOf(await _Setup(version, file).overview.progress());

        expect(
          rows.where((row) => row.state == DownloadState.paused),
          hasLength(1),
        );
        expect(
          rows.where((row) => row.state == DownloadState.completed),
          hasLength(version == '4.4.5' ? 2 : 1),
        );
      }
    });
  });

  for (final version in ['5.0.4', '5.1.4']) {
    group('recorded details of $version', () {
      test('reads a seeding torrent', () async {
        final reader = _reader(version, 'properties_complete.json');

        final details = valueOf(await reader.details(_hash));

        expect(details.totalSize, 2097152);
        expect(details.progress, 1);
        expect(details.piecesHave, 2);
        expect(details.piecesTotal, 2);
        expect(details.pieceSize, 1048576);
        expect(details.isPrivate, isFalse);
        expect(details.completedOn, isNotNull);
        expect(details.eta, isNull);
      });

      test('reads a torrent that waits', () async {
        final reader = _reader(version, 'properties_waiting.json');

        final details = valueOf(await reader.details(_hash));

        expect(details.totalSize, 5242880);
        expect(details.completedOn, isNull);
        expect(details.piecesHave, 0);
        expect(details.piecesTotal, 5);
      });

      test('reads the files', () async {
        final complete = valueOf(
          await _reader(version, 'files_complete.json').files(_hash),
        );
        final waiting = valueOf(
          await _reader(version, 'files_waiting.json').files(_hash),
        );

        expect(complete.single.size, 2097152);
        expect(complete.single.done, isTrue);
        expect(waiting.single.size, 5242880);
        expect(waiting.single.progress, 0);
      });
    });
  }

  group('recorded trackers that cannot be reached', () {
    for (final (version, message) in [
      ('4.4.5', null),
      ('5.0.4', 'timed out'),
      ('5.1.4', 'timed out'),
      ('5.3.1', 'Connection refused'),
    ]) {
      test(
        '$version shows the host and the reason, never an address',
        () async {
          final reader = _reader(version, 'trackers_unreachable.json');

          final trackers = valueOf(await reader.trackers(_hash));

          expect(trackers.take(3).map((t) => t.kind), [
            TrackerKind.dht,
            TrackerKind.pex,
            TrackerKind.lsd,
          ]);
          final server = trackers.last;
          expect(server.kind, TrackerKind.server);
          expect(server.host, 'redacted.invalid');
          expect(
            server.status,
            version == '4.4.5'
                ? TrackerStatus.updating
                : TrackerStatus.notWorking,
          );
          expect(server.message, message);
        },
      );
    }
  });
}
