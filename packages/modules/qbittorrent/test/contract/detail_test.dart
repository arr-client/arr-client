import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qbittorrent/src/adapters/torrent_detail_reader.dart';
import 'package:qbittorrent/src/api/qbittorrent_api.dart';
import 'package:qbittorrent/src/models/torrent_detail.dart';

import 'support.dart';

const _hash = 'abcdef0000000000000000000000000000000001';

const _versions = ['4.4.5', '5.3.1'];

const _secret = 'SECRETPASSKEY456';

TorrentDetailReader _reader(FakeHttp http) =>
    TorrentDetailReader(QbittorrentApi(context(http)), _Silent());

class _Silent implements Logger {
  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {}
}

FakeHttp _serving(Map<String, Answer> answers) => FakeHttp(
  (request) =>
      answers[request.path] ??
      error(const NotFound(), status: 404, body: 'Not Found'),
);

Answer _recorded(String version, String name) =>
    ok(fixture(version, name), type: 'application/json');

void main() {
  for (final version in _versions) {
    group('recorded details of $version', () {
      test('reads a seeding torrent', () async {
        final http = _serving({
          'api/v2/torrents/properties': _recorded(
            version,
            'properties_complete.json',
          ),
        });

        final details = valueOf(await _reader(http).details(_hash));

        expect(details.totalSize, 30200);
        expect(details.progress, 1);
        expect(details.piecesHave, 2);
        expect(details.piecesTotal, 2);
        expect(details.pieceSize, 16384);
        expect(details.addedOn, DateTime.utc(2026, 12, 11, 10, 34, 32));
        expect(details.completedOn, isNotNull);
        expect(details.eta, isNull);
        expect(details.ratio, 0);
        expect(details.connections, 0);
      });

      test('reads a torrent that waits', () async {
        final http = _serving({
          'api/v2/torrents/properties': _recorded(
            version,
            'properties_waiting.json',
          ),
        });

        final details = valueOf(await _reader(http).details(_hash));

        expect(details.totalSize, 5100);
        expect(details.completedOn, isNull);
        expect(details.createdOn, isNull);
        expect(details.lastSeenComplete, isNull);
        expect(details.piecesHave, 0);
      });

      test('knows whether the torrent is private only where told', () async {
        final http = _serving({
          'api/v2/torrents/properties': _recorded(
            version,
            'properties_complete.json',
          ),
        });

        final details = valueOf(await _reader(http).details(_hash));

        expect(details.isPrivate, version == '5.3.1' ? isTrue : isNull);
      });

      test('reads the files with their priority', () async {
        final http = _serving({
          'api/v2/torrents/files': _recorded(version, 'files_complete.json'),
        });

        final files = valueOf(await _reader(http).files(_hash));

        expect(files, hasLength(2));
        expect(files.first.size, 30000);
        expect(files.first.priority, FilePriority.high);
        expect(files.first.done, isTrue);
        expect(files.last.priority, FilePriority.normal);
      });

      test('reads a skipped file', () async {
        final http = _serving({
          'api/v2/torrents/files': _recorded(version, 'files_waiting.json'),
        });

        final files = valueOf(await _reader(http).files(_hash));

        expect(files.last.priority, FilePriority.skipped);
        expect(files.last.progress, 0);
      });

      test('shows the tracker host and never the address', () async {
        final http = _serving({
          'api/v2/torrents/trackers': _recorded(
            version,
            'trackers_private.json',
          ),
        });

        final trackers = valueOf(await _reader(http).trackers(_hash));

        expect(trackers, hasLength(5));
        expect(trackers.take(3).map((t) => t.kind), [
          TrackerKind.dht,
          TrackerKind.pex,
          TrackerKind.lsd,
        ]);
        expect(trackers.first.status, TrackerStatus.disabled);
        expect(trackers.first.message, 'This torrent is private');
        expect(trackers[3].kind, TrackerKind.server);
        expect(trackers[3].host, 'redacted.invalid');
        expect(trackers[3].status, TrackerStatus.notWorking);
        expect(trackers[4].host, isNull);
        expect(trackers[3].tier, 0);
        expect(trackers[4].tier, 1);
      });

      test('reads the public trackers', () async {
        final http = _serving({
          'api/v2/torrents/trackers': _recorded(
            version,
            'trackers_public.json',
          ),
        });

        final trackers = valueOf(await _reader(http).trackers(_hash));

        expect(trackers.first.status, TrackerStatus.working);
        expect(trackers.first.tier, isNull);
        expect(
          trackers.last.status,
          version == '5.3.1'
              ? TrackerStatus.notContacted
              : TrackerStatus.notWorking,
        );
      });

      test('asks only for the hash', () async {
        final http = _serving({
          'api/v2/torrents/properties': _recorded(
            version,
            'properties_complete.json',
          ),
          'api/v2/torrents/files': _recorded(version, 'files_complete.json'),
          'api/v2/torrents/trackers': _recorded(
            version,
            'trackers_public.json',
          ),
        });
        final reader = _reader(http);

        await reader.details(_hash);
        await reader.files(_hash);
        await reader.trackers(_hash);

        expect(
          [for (final r in http.requests) r.path],
          [
            'api/v2/torrents/properties',
            'api/v2/torrents/files',
            'api/v2/torrents/trackers',
          ],
        );
        for (final request in http.requests) {
          expect(request.method, HttpMethod.get);
          expect(request.query, {
            'hash': [_hash],
          });
          expect(request.body, isNull);
        }
      });
    });
  }

  group('failures', () {
    test('a torrent that is gone is not found on all three reads', () async {
      final reader = _reader(_serving({}));

      expect(failureOf(await reader.details(_hash)), isA<NotFound>());
      expect(failureOf(await reader.files(_hash)), isA<NotFound>());
      expect(failureOf(await reader.trackers(_hash)), isA<NotFound>());
    });

    test('a hash of the wrong shape asks nothing', () async {
      final http = _serving({});
      final reader = _reader(http);

      for (final hash in ['', 'all', '../x', 'abc', '$_hash&x=1', 'g' * 40]) {
        expect(failureOf(await reader.details(hash)), isA<NotFound>());
        expect(failureOf(await reader.files(hash)), isA<NotFound>());
        expect(failureOf(await reader.trackers(hash)), isA<NotFound>());
      }
      expect(http.requests, isEmpty);
    });

    test('a 64 character hash is read', () async {
      final http = _serving({'api/v2/torrents/files': json(<Object?>[])});

      valueOf(await _reader(http).files('a' * 64));

      expect(http.requests, hasLength(1));
    });

    test('an unreachable server is passed on', () async {
      final reader = _reader(FakeHttp.always(error(const Unreachable())));

      expect(failureOf(await reader.details(_hash)), isA<Unreachable>());
    });

    test('a sign-in page is an interception', () async {
      final reader = _reader(FakeHttp.always(ok(loginPage, type: 'text/html')));

      expect(failureOf(await reader.trackers(_hash)), isA<ProxyInterception>());
    });

    test('an answer of the wrong shape is malformed', () async {
      const bad = {
        '[]': (true, false, false),
        '"x"': (true, true, true),
        'not json': (true, true, true),
        '{"a":1}': (false, true, true),
      };
      for (final MapEntry(key: body, value: malformed) in bad.entries) {
        final reader = _reader(
          _serving({
            'api/v2/torrents/properties': ok(body),
            'api/v2/torrents/files': ok(body),
            'api/v2/torrents/trackers': ok(body),
          }),
        );
        final answers = [
          await reader.details(_hash),
          await reader.files(_hash),
          await reader.trackers(_hash),
        ];
        final expected = [malformed.$1, malformed.$2, malformed.$3];
        for (final (index, answer) in answers.indexed) {
          expect(
            switch (answer) {
              Err(:final error) => error is MalformedResponse,
              Ok() => false,
            },
            expected[index],
            reason: '$body $index',
          );
        }
      }
    });

    test('a file list with something else in it is malformed', () async {
      final reader = _reader(
        _serving({
          'api/v2/torrents/files': json(['x']),
          'api/v2/torrents/trackers': json([5]),
        }),
      );

      expect(failureOf(await reader.files(_hash)), isA<MalformedResponse>());
      expect(failureOf(await reader.trackers(_hash)), isA<MalformedResponse>());
    });
  });

  group('privacy', () {
    test('the tracker address, passkey and paths are not kept', () async {
      final http = _serving({
        'api/v2/torrents/trackers': json([
          {
            'url': 'https://tracker.invalid/$_secret/announce?passkey=$_secret',
            'status': 4,
            'tier': 0,
            'msg':
                'Unauthorized https://tracker.invalid/announce?passkey=$_secret '
                'at 192.168.1.20:6881 /home/someone/$_secret',
            'endpoints': [
              {'name': '[::1]:6881', 'msg': 'x'},
              {'name': '127.0.0.1:6881', 'msg': 'x'},
            ],
          },
        ]),
        'api/v2/torrents/properties': json({
          'save_path': '/home/someone/$_secret',
          'comment': 'https://tracker.invalid/$_secret',
          'created_by': 'someone@example.invalid',
          'total_size': 5,
          'infohash_v1': _hash,
        }),
      });
      final reader = _reader(http);

      final tracker = valueOf(await reader.trackers(_hash)).single;
      final details = valueOf(await reader.details(_hash));

      expect(tracker.host, 'tracker.invalid');
      final kept = [
        tracker.host,
        tracker.message,
        '${tracker.kind}',
        '${details.totalSize}',
      ].join(' ');
      expect(kept, isNot(contains(_secret)));
      expect(kept, isNot(contains('passkey')));
      expect(kept, isNot(contains('192.168')));
      expect(kept, isNot(contains('/home')));
      expect(tracker.message, contains('[redacted]'));
    });

    test('a host that is an address is not shown', () {
      expect(trackerHost('http://192.168.1.20:6969/announce'), isNull);
      expect(trackerHost('http://[::1]:6969/announce'), isNull);
      expect(trackerHost('udp://10.0.0.1:80'), isNull);
      expect(trackerHost('magnet:?xt=urn:btih:abc'), isNull);
      expect(trackerHost('not a url'), isNull);
      expect(trackerHost(''), isNull);
      expect(
        trackerHost('https://Tracker.Example.INVALID:443/x?k=$_secret'),
        'tracker.example.invalid',
      );
      expect(
        trackerHost('udp://backup.invalid:6969/announce'),
        'backup.invalid',
      );
    });

    test('a file name is kept relative inside the torrent', () {
      expect(
        relativeFileName('Show/Extras/notes.txt'),
        'Show/Extras/notes.txt',
      );
      expect(
        relativeFileName('Show\\Extras\\notes.txt'),
        'Show/Extras/notes.txt',
      );
      expect(relativeFileName('/home/someone/Show/a.mkv'), 'a.mkv');
      expect(relativeFileName('C:\\Users\\someone\\a.mkv'), 'a.mkv');
      expect(relativeFileName('../../etc/passwd'), 'etc/passwd');
      expect(relativeFileName('./a.mkv'), 'a.mkv');
      expect(relativeFileName('///'), isNull);
      expect(relativeFileName(''), isNull);
    });

    test('a file of the answer has no path', () async {
      final http = _serving({
        'api/v2/torrents/files': json([
          {
            'index': 0,
            'name': '/home/someone/$_secret/a.mkv',
            'size': 1,
            'progress': 0.5,
            'priority': 1,
          },
        ]),
      });

      final file = valueOf(await _reader(http).files(_hash)).single;

      expect(file.name, 'a.mkv');
    });
  });

  group('values', () {
    test('priorities map to words', () {
      expect(priorityOfWire(0), FilePriority.skipped);
      expect(priorityOfWire(1), FilePriority.normal);
      expect(priorityOfWire(4), FilePriority.normal);
      expect(priorityOfWire(6), FilePriority.high);
      expect(priorityOfWire(7), FilePriority.maximal);
      expect(priorityOfWire(-1), FilePriority.mixed);
      expect(priorityOfWire(9), FilePriority.unknown);
      expect(priorityOfWire('x'), FilePriority.unknown);
      expect(priorityOfWire(null), FilePriority.unknown);
    });

    test('tracker states map to words', () {
      expect(statusOfTracker(0), TrackerStatus.disabled);
      expect(statusOfTracker(1), TrackerStatus.notContacted);
      expect(statusOfTracker(2), TrackerStatus.working);
      expect(statusOfTracker(3), TrackerStatus.updating);
      expect(statusOfTracker(4), TrackerStatus.notWorking);
      expect(statusOfTracker(null), TrackerStatus.notWorking);
    });

    test('values of the wrong kind or out of range are ignored', () {
      final details = TorrentDetails.parse(
        jsonEncode({
          'total_size': -5,
          'progress': 7,
          'share_ratio': 'x',
          'eta': 8640000,
          'seeding_time': -1,
          'addition_date': 0,
          'is_private': 'yes',
          'pieces_num': 'x',
        }),
      )!;

      expect(details.totalSize, 0);
      expect(details.progress, 1);
      expect(details.ratio, 0);
      expect(details.eta, isNull);
      expect(details.seedingTime, isNull);
      expect(details.addedOn, isNull);
      expect(details.isPrivate, isNull);
      expect(details.piecesTotal, 0);
    });

    test('progress comes from the pieces when it is not given', () {
      final details = TorrentDetails.parse(
        jsonEncode({'pieces_num': 4, 'pieces_have': 1}),
      )!;

      expect(details.progress, 0.25);
    });

    test('the share ratio can be above the limit', () {
      expect(TorrentDetails.parse('{"share_ratio":-1}')!.ratio, -1);
      expect(TorrentDetails.parse('{"share_ratio":1.5}')!.ratio, 1.5);
    });

    test('a file without an index takes its place in the list', () {
      final files = TorrentFile.parseAll(
        '[{"name":"a","size":1},{"name":"b","size":2,"index":7}]',
      )!;

      expect(files.map((f) => f.index), [0, 7]);
      expect(files.first.priority, FilePriority.unknown);
    });
  });
}
