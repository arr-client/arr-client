import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qbittorrent/qbittorrent_module.dart';
import 'package:qbittorrent/src/adapters/torrent_feed.dart';
import 'package:qbittorrent/src/api/qbittorrent_api.dart';
import 'package:qbittorrent/src/models/torrent.dart';
import 'package:qbittorrent/src/models/torrent_store.dart';

import 'support.dart';

String _hash(int n) => 'abcdef${'$n'.padLeft(34, '0')}';

class _Cache extends Fake implements CacheScope {}

class _Silent implements Logger {
  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {}
}

typedef _Setup = ({FakeHttp http, TorrentFeed feed});

_Setup _setup(Answer Function(int rid, int call) answer) {
  var call = 0;
  final http = FakeHttp((request) {
    final rid = int.parse(request.query['rid']!.single);
    return answer(rid, call++);
  });
  return (
    http: http,
    feed: TorrentFeed(QbittorrentApi(context(http)), _Silent(), _Cache()),
  );
}

Answer _recorded(String version, String name) =>
    ok(fixture(version, name), type: 'application/json');

Map<String, Torrent> _byHash(TorrentSnapshot snapshot) => {
  for (final torrent in snapshot.items) torrent.hash: torrent,
};

Future<TorrentSnapshot> _read(TorrentFeed feed) async =>
    valueOf(await feed.read());

List<String> _rids(FakeHttp http) => [
  for (final request in http.requests) request.query['rid']!.single,
];

void main() {
  group('a list over the size limit', () {
    const over = Err<ServiceResponse, HttpError>(
      HttpError(MalformedResponse(tooLarge: true)),
    );

    test('is reported as too large to read', () async {
      final setup = _setup((_, _) => over);

      final answer = await setup.feed.read();

      final failure = (answer as Err<TorrentSnapshot, ServiceFailure>).error;
      expect(failure, isA<NotReady>());
      expect(setup.feed.tooLarge, isTrue);
    });

    test('is not read again until a read is asked for again', () async {
      final setup = _setup((_, _) => over);

      await setup.feed.read();
      await setup.feed.read();
      await setup.feed.read();

      expect(_rids(setup.http), ['0']);
    });

    test('is read once more on an explicit retry', () async {
      final setup = _setup((_, _) => over);
      await setup.feed.read();

      final again = await setup.feed.read(retry: true);

      expect(again, isA<Err<TorrentSnapshot, ServiceFailure>>());
      expect(_rids(setup.http), ['0', '0']);
    });

    test('is read and kept when it has become small enough', () async {
      var small = false;
      final setup = _setup(
        (_, _) => small ? _recorded('5.3.1', 'maindata_full.json') : over,
      );
      await setup.feed.read();
      small = true;

      final snapshot = valueOf(await setup.feed.read(retry: true));

      expect(snapshot.items, hasLength(8));
      expect(setup.feed.tooLarge, isFalse);
    });

    test('is not latched by an answer that is only malformed', () async {
      final setup = _setup((_, _) => ok('{', type: 'application/json'));

      await setup.feed.read();
      await setup.feed.read();

      expect(setup.feed.tooLarge, isFalse);
      expect(_rids(setup.http), ['0', '0']);
    });

    test('is not latched by a failure that is not about size', () async {
      final setup = _setup((_, _) => error(const Unreachable()));

      await setup.feed.read();
      await setup.feed.read();

      expect(setup.feed.tooLarge, isFalse);
      expect(_rids(setup.http), ['0', '0']);
    });
  });

  for (final version in ['4.4.5', '5.3.1']) {
    final full = maindata(version);
    final partial = maindata(version, 'maindata_partial.json');
    final rid = full['rid']! as int;

    group('recorded sync of $version', () {
      test('reads every torrent of the first answer', () async {
        final setup = _setup(
          (_, _) => _recorded(version, 'maindata_full.json'),
        );

        final snapshot = await _read(setup.feed);

        expect(snapshot.items, hasLength(8));
        expect(_rids(setup.http), ['0']);
        expect(
          snapshot.counts.values.fold<int>(0, (sum, count) => sum + count),
          lessThanOrEqualTo(8),
        );
      });

      test('merges the partial answer into the list it kept', () async {
        final setup = _setup(
          (rid, _) => rid == 0
              ? _recorded(version, 'maindata_full.json')
              : _recorded(version, 'maindata_partial.json'),
        );
        final before = _byHash(await _read(setup.feed));

        final after = _byHash(await _read(setup.feed));

        expect(_rids(setup.http), ['0', '$rid']);
        final changes = partial['torrents']! as Map<String, Object?>;
        final removed = (partial['torrents_removed']! as List<Object?>)
            .cast<String>();
        expect(after, hasLength(before.length - removed.length));
        for (final hash in removed) {
          expect(before, contains(hash));
          expect(after, isNot(contains(hash)));
        }
        for (final MapEntry(key: hash, value: fields) in changes.entries) {
          final changed = (fields! as Map<String, Object?>)['state'];
          if (changed is String) {
            expect(after[hash]!.wireState, changed);
            expect(before[hash]!.wireState, isNot(changed));
          }
        }
        for (final hash in after.keys) {
          if (!changes.containsKey(hash)) {
            expect(identical(after[hash], before[hash]), isTrue);
          }
        }
      });

      test('keeps what a partial answer does not mention', () async {
        final setup = _setup(
          (rid, _) => rid == 0
              ? _recorded(version, 'maindata_full.json')
              : _recorded(version, 'maindata_partial.json'),
        );
        final before = _byHash(await _read(setup.feed));
        final after = _byHash(await _read(setup.feed));

        for (final MapEntry(key: hash, value: torrent) in after.entries) {
          expect(torrent.name, before[hash]!.name);
          expect(torrent.size, before[hash]!.size);
        }
      });

      test('replaces everything when the server says full update', () async {
        final setup = _setup(
          (rid, _) => rid == 0
              ? _recorded(version, 'maindata_full.json')
              : _recorded(version, 'maindata_wrong_rid.json'),
        );
        await _read(setup.feed);

        final again = await _read(setup.feed);

        expect(_rids(setup.http), ['0', '$rid']);
        expect(again.items, hasLength(7));
      });
    });
  }

  group('sync', () {
    Answer body(Map<String, Object?> fields) => json(fields);

    test('drops a torrent the full update no longer has', () async {
      final setup = _setup(
        (rid, call) => call == 0
            ? body({
                'rid': 1,
                'full_update': true,
                'torrents': {
                  _hash(1): {'name': 'a'},
                  _hash(2): {'name': 'b'},
                },
              })
            : body({
                'rid': 5,
                'full_update': true,
                'torrents': {
                  _hash(2): {'name': 'b'},
                },
              }),
      );
      await _read(setup.feed);

      final again = await _read(setup.feed);

      expect(again.items.map((t) => t.hash), [_hash(2)]);
    });

    test('merges a partial update field by field', () async {
      final setup = _setup(
        (rid, call) => call == 0
            ? body({
                'rid': 1,
                'full_update': true,
                'torrents': {
                  _hash(1): {
                    'name': 'a',
                    'state': 'downloading',
                    'progress': 0.25,
                    'dlspeed': 100,
                    'eta': 60,
                    'tags': 'x, y',
                  },
                },
              })
            : body({
                'rid': 2,
                'torrents': {
                  _hash(1): {'progress': 0.5, 'eta': 8640000},
                },
              }),
      );
      await _read(setup.feed);

      final torrent = (await _read(setup.feed)).items.single;

      expect(torrent.name, 'a');
      expect(torrent.progress, 0.5);
      expect(torrent.downSpeed, 100);
      expect(torrent.eta, isNull);
      expect(torrent.state, TorrentState.downloading);
      expect(torrent.tags, ['x', 'y']);
    });

    test('adds a torrent that only a partial update has', () async {
      final setup = _setup(
        (rid, call) => call == 0
            ? body({'rid': 1, 'full_update': true, 'torrents': {}})
            : body({
                'rid': 2,
                'torrents': {
                  _hash(7): {'name': 'new', 'state': 'stalledDL'},
                },
              }),
      );
      await _read(setup.feed);

      final torrent = (await _read(setup.feed)).items.single;

      expect(torrent.name, 'new');
      expect(torrent.state, TorrentState.stalled);
    });

    test('asks again from the start when the rid went back', () async {
      final setup = _setup(
        (rid, call) => switch (call) {
          0 => body({
            'rid': 9,
            'full_update': true,
            'torrents': {
              _hash(1): {'name': 'a'},
            },
          }),
          1 => body({
            'rid': 1,
            'torrents': {
              _hash(2): {'name': 'b'},
            },
          }),
          _ => body({
            'rid': 2,
            'full_update': true,
            'torrents': {
              _hash(3): {'name': 'c'},
            },
          }),
        },
      );
      await _read(setup.feed);

      final again = await _read(setup.feed);

      expect(_rids(setup.http), ['0', '9', '0']);
      expect(again.items.map((t) => t.hash), [_hash(3)]);
    });

    test('reads from the start again after a failed read', () async {
      final setup = _setup(
        (rid, call) => switch (call) {
          0 => body({
            'rid': 4,
            'full_update': true,
            'torrents': {
              _hash(1): {'name': 'a'},
            },
          }),
          1 => error(const Unreachable()),
          _ => body({
            'rid': 6,
            'full_update': true,
            'torrents': {
              _hash(1): {'name': 'a'},
            },
          }),
        },
      );
      await _read(setup.feed);
      expect(failureOf(await setup.feed.read()), isA<Unreachable>());
      expect(setup.feed.last!.items, hasLength(1));

      await _read(setup.feed);

      expect(_rids(setup.http), ['0', '4', '0']);
    });

    test(
      'keeps the list and reads from the start after a bad answer',
      () async {
        final setup = _setup(
          (rid, call) => switch (call) {
            0 => body({
              'rid': 4,
              'full_update': true,
              'torrents': {
                _hash(1): {'name': 'a'},
              },
            }),
            1 => body({
              'rid': 5,
              'torrents': {_hash(1): 'broken'},
            }),
            _ => body({'rid': 6, 'full_update': true, 'torrents': {}}),
          },
        );
        await _read(setup.feed);

        expect(failureOf(await setup.feed.read()), isA<MalformedResponse>());
        expect(setup.feed.last!.items.single.name, 'a');
        await _read(setup.feed);

        expect(_rids(setup.http), ['0', '4', '0']);
      },
    );

    test('does one request for reads that overlap', () async {
      final setup = _setup((_, _) => _recorded('5.3.1', 'maindata_full.json'));

      final both = await Future.wait([setup.feed.read(), setup.feed.read()]);

      expect(valueOf(both.first), same(valueOf(both.last)));
      expect(setup.http.requests, hasLength(1));
    });

    test('leaves out the tracker, links and paths', () async {
      final setup = _setup(
        (_, _) => body({
          'rid': 1,
          'full_update': true,
          'torrents': {
            _hash(1): {
              'name': 'a',
              'tracker': 'http://t.invalid/announce?passkey=SECRETKEY',
              'magnet_uri': 'magnet:?xt=urn:btih:SECRETKEY',
              'save_path': '/home/someone/SECRETKEY',
              'content_path': '/home/someone/SECRETKEY/a',
            },
          },
        }),
      );

      final torrent = (await _read(setup.feed)).items.single;

      expect(
        [
          torrent.name,
          torrent.category,
          torrent.error,
          torrent.hash,
          ...torrent.tags,
        ].join(' '),
        isNot(contains('SECRETKEY')),
      );
    });

    test('summarises the groups, categories and tags', () async {
      final setup = _setup(
        (_, _) => body({
          'rid': 1,
          'full_update': true,
          'torrents': {
            _hash(1): {'state': 'downloading', 'category': 'tv', 'tags': 'b,a'},
            _hash(2): {'state': 'metaDL', 'category': 'tv', 'tags': 'a'},
            _hash(3): {'state': 'pausedUP'},
            _hash(4): {'state': 'queuedDL'},
            _hash(5): {'state': 'missingFiles'},
          },
        }),
      );

      final snapshot = await _read(setup.feed);

      expect(snapshot.counts, {
        TorrentGroup.downloading: 2,
        TorrentGroup.stalled: 0,
        TorrentGroup.paused: 0,
        TorrentGroup.completed: 1,
        TorrentGroup.error: 1,
      });
      expect(snapshot.categories, ['tv']);
      expect(snapshot.tags, ['a', 'b']);
    });
  });

  group('readers', () {
    Answer fullAnswer(int rid) => json({
      'rid': rid + 1,
      'full_update': rid == 0,
      'torrents': rid == 0
          ? {
              _hash(1): {'name': 'a', 'state': 'stalledDL'},
            }
          : <String, Object?>{},
    });

    test('a queue read and the board share one feed and one rid', () async {
      final http = FakeHttp(
        (request) => fullAnswer(int.parse(request.query['rid']!.single)),
      );
      final instance = context(http);
      final module = QbittorrentModule();
      final queue = module.capability<DownloadProgressProvider>(instance)!;
      final again = module.capability<DownloadProgressProvider>(instance)!;

      valueOf(await queue.progress());
      valueOf(await again.progress());
      valueOf(await queue.progress());

      expect(_rids(http), ['0', '1', '2']);
    });

    test('two instances keep separate rids', () async {
      final left = FakeHttp(
        (request) => fullAnswer(int.parse(request.query['rid']!.single)),
      );
      final right = FakeHttp(
        (request) => fullAnswer(int.parse(request.query['rid']!.single)),
      );
      final module = QbittorrentModule();
      final one = module.capability<DownloadProgressProvider>(context(left))!;
      final two = module.capability<DownloadProgressProvider>(context(right))!;

      valueOf(await one.progress());
      valueOf(await one.progress());
      valueOf(await two.progress());

      expect(_rids(left), ['0', '1']);
      expect(_rids(right), ['0']);
    });

    test('an answer over the limit fails one instance only', () async {
      final large = FakeHttp.always(
        error(const MalformedResponse(tooLarge: true)),
      );
      final fine = FakeHttp.server('5.3.1');
      final module = QbittorrentModule();
      final broken = module.capability<DownloadProgressProvider>(
        context(large),
      )!;
      final other = module.capability<DownloadProgressProvider>(context(fine))!;

      expect(failureOf(await broken.progress()), isA<NotReady>());
      expect(valueOf(await other.progress()), hasLength(8));
      expect(failureOf(await broken.progress()), isA<NotReady>());
      expect(large.requests, hasLength(1));
    });
  });

  group('scale', () {
    const count = 100000;

    String full() => jsonEncode({
      'rid': 1,
      'full_update': true,
      'torrents': {
        for (var n = 0; n < count; n++)
          'h$n': {
            'name': 'Torrent number $n',
            'size': n,
            'progress': (n % 100) / 100,
            'state': n.isEven ? 'stalledDL' : 'uploading',
            'category': 'c${n % 20}',
            'tags': 't${n % 7}',
          },
      },
    });

    test('reads 100000 torrents and merges changes without a rescan', () async {
      final first = full();
      final setup = _setup(
        (rid, call) => call == 0
            ? ok(first, type: 'application/json')
            : json({
                'rid': 2,
                'torrents': {
                  'h5': {'progress': 0.99},
                  'new': {'name': 'added'},
                },
                'torrents_removed': ['h6'],
              }),
      );

      final watch = Stopwatch()..start();
      final snapshot = await _read(setup.feed);
      final firstRead = watch.elapsedMilliseconds;
      final merged = await _read(setup.feed);
      final merge = watch.elapsedMilliseconds - firstRead;

      expect(snapshot.items, hasLength(count));
      expect(merged.items, hasLength(count));
      expect(snapshot.categories, hasLength(20));
      expect(snapshot.tags, hasLength(7));
      expect(_byHash(merged)['h5']!.progress, 0.99);
      expect(_byHash(merged), isNot(contains('h6')));
      expect(firstRead, lessThan(20000));
      expect(merge, lessThan(10000));
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  group('torrent fields', () {
    Torrent apply(Map<String, Object?> fields) =>
        Torrent.empty(_hash(1)).apply(fields);

    test('splits tags and drops the empty ones', () {
      expect(apply({'tags': ' a, ,b,'}).tags, ['a', 'b']);
      expect(apply({'tags': ''}).tags, isEmpty);
    });

    test('has no added day for a torrent that has none', () {
      expect(apply({'added_on': 0}).addedOn, isNull);
      expect(apply({'added_on': -1}).addedOn, isNull);
      expect(apply({'added_on': 86400}).addedOn, DateTime.utc(1970, 1, 2));
    });

    test('keeps the word of a state it does not know', () {
      final torrent = apply({'state': 'brandNewState'});

      expect(torrent.state, TorrentState.unknown);
      expect(torrent.wireState, 'brandNewState');
    });

    test('puts the states of 4.4 and 5.x in the same groups', () {
      expect(apply({'state': 'pausedDL'}).group, TorrentGroup.paused);
      expect(apply({'state': 'stoppedDL'}).group, TorrentGroup.paused);
      expect(apply({'state': 'pausedUP'}).group, TorrentGroup.completed);
      expect(apply({'state': 'stoppedUP'}).group, TorrentGroup.completed);
      expect(apply({'state': 'pausedUP'}).state, TorrentState.completedPaused);
      expect(
        apply({'state': 'stoppedUP'}).state,
        TorrentState.completedStopped,
      );
    });

    test('ignores a value of the wrong kind', () {
      final torrent = apply({
        'name': 5,
        'size': 'x',
        'progress': 'x',
        'ratio': double.nan,
        'num_seeds': -3,
      });

      expect(torrent.name, '');
      expect(torrent.size, 0);
      expect(torrent.progress, 0);
      expect(torrent.ratio, 0);
      expect(torrent.seeds, 0);
    });

    test('cuts and redacts the reason of an error', () {
      final torrent = apply({
        'error':
            'I/O error: /home/someone/files/a.mkv at 192.168.1.20:6881 '
            'http://tracker.invalid/announce?passkey=0123456789abcdef '
            '${'x' * 400}',
      });

      final text = torrent.error!;
      expect(text, contains('[redacted]'));
      expect(text, isNot(contains('/home/someone')));
      expect(text, isNot(contains('192.168')));
      expect(text, isNot(contains('passkey')));
      expect(text.runes.length, lessThanOrEqualTo(161));
    });

    test('has no reason for an empty error', () {
      expect(apply({'error': '  '}).error, isNull);
    });
  });
}
