import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qbittorrent/qbittorrent_module.dart';

import 'support.dart';

String _hash(int n) => 'abcdef${'$n'.padLeft(34, '0')}';

Future<Result<List<DownloadProgress>, ServiceFailure>> _progress(
  FakeHttp http, {
  AuthKind authKind = AuthKind.userPassword,
}) => QbittorrentModule()
    .capability<DownloadProgressProvider>(context(http, authKind: authKind))!
    .progress();

FakeHttp _listing(Answer answer) =>
    FakeHttp.server('5.3.1', maindataAnswer: answer);

Answer _full(Map<String, Map<String, Object?>> torrents) =>
    json({'rid': 1, 'full_update': true, 'torrents': torrents});

Future<DownloadProgress> _one(
  Map<String, Object?> changes, {
  Set<String> without = const {},
}) async {
  final torrent = {...torrents('5.3.1').values.first, ...changes}
    ..removeWhere((key, _) => without.contains(key));
  return valueOf(await _progress(_listing(_full({_hash(1): torrent})))).single;
}

Future<ServiceFailure> _failure(
  Answer answer, {
  AuthKind authKind = AuthKind.userPassword,
}) async => failureOf(await _progress(_listing(answer), authKind: authKind));

void main() {
  group('capability', () {
    final module = QbittorrentModule();

    test('offers download progress and health, and nothing else', () {
      const probe = ProbeResult(product: 'qBittorrent', version: '5.3.1');

      expect(module.capabilitiesFor(probe, null), {
        CapabilityKind.downloadProgress,
        CapabilityKind.health,
      });
    });

    test('has the torrent board and the torrent screen', () {
      expect(module.routes().map((screen) => screen.path), [
        'qbittorrent/torrents',
        'qbittorrent/torrent',
      ]);
    });

    test('names the route of the torrent board', () {
      final entry = module.capability<DownloadProgressProvider>(
        context(FakeHttp.server('5.3.1')),
      );

      expect(entry, isA<TorrentBoardEntry>());
      expect(
        (entry! as TorrentBoardEntry).torrentsRoute.location,
        '/instances/i1/qbittorrent/torrents',
      );
    });

    test('is built without a request', () {
      final http = FakeHttp.server('5.3.1');
      final instance = context(http);

      expect(module.capability<DownloadProgressProvider>(instance), isNotNull);
      expect(module.capability<QueueProvider>(instance), isNull);
      expect(module.capability<LibraryProvider>(instance), isNull);
      expect(http.requests, isEmpty);
    });
  });

  group('request', () {
    for (final authKind in [AuthKind.apiKey, AuthKind.userPassword]) {
      test('is one incremental read, with ${authKind.name}', () async {
        final http = FakeHttp.server('5.3.1');

        valueOf(await _progress(http, authKind: authKind));

        final request = http.requests.single;
        expect(request.method, HttpMethod.get);
        expect(request.path, 'api/v2/sync/maindata');
        expect(request.query, {
          'rid': ['0'],
        });
        expect(request.headers, isEmpty);
        expect(request.body, isNull);
        expectNoOrigin(request);
      });
    }

    test('shares the read with the torrent board', () async {
      final http = FakeHttp.server('5.3.1');
      final instance = context(http);
      final module = QbittorrentModule();
      final entry = module.capability<DownloadProgressProvider>(instance)!;

      final reads = await Future.wait([entry.progress(), entry.progress()]);

      expect(valueOf(reads.first), hasLength(8));
      expect(valueOf(reads.last), hasLength(8));
      expect(http.requests, hasLength(1));
    });
  });

  group('recorded lists', () {
    for (final version in versions.where((v) => v != '5.1.4')) {
      test('reads $version', () async {
        final recorded = torrents(version);

        final result = valueOf(await _progress(FakeHttp.server(version)));

        expect(
          result.map((torrent) => torrent.hash),
          unorderedEquals(recorded.keys),
        );
        for (final torrent in result) {
          expect(torrent.instanceId, 'i1');
          expect(torrent.progress, inInclusiveRange(0, 1));
          expect(torrent.downSpeed, 0);
          expect(torrent.eta, isNull);
          expect(torrent.state, isNot(DownloadState.unknown));
        }
      });
    }

    test('maps the states 4.4 recorded', () async {
      final result = valueOf(await _progress(FakeHttp.server('4.4.5')));
      final states = {for (final t in result) t.hash: t.state};

      expect(states.values.toSet(), {
        DownloadState.queued,
        DownloadState.completed,
        DownloadState.error,
        DownloadState.paused,
        DownloadState.stalled,
      });
    });

    test('maps the states 5.3 recorded', () async {
      final result = valueOf(await _progress(FakeHttp.server('5.3.1')));
      final states = {for (final t in result) t.hash: t.state};

      expect(states.values.toSet(), {
        DownloadState.stalled,
        DownloadState.completed,
        DownloadState.seeding,
        DownloadState.error,
        DownloadState.paused,
      });
    });
  });

  group('hashes', () {
    test('names one hash once', () async {
      final torrent = await _one({});

      expect(torrent.hash, _hash(1));
      expect(torrent.infohashV1, isNull);
    });

    test('keeps both hashes of a hybrid torrent', () async {
      final torrent = await _one({'infohash_v1': _hash(2)});

      expect(torrent.hash, _hash(1));
      expect(torrent.infohashV1, _hash(2));
    });

    test('has no version 1 hash for a version 2 torrent', () async {
      final torrent = await _one({'infohash_v1': ''});

      expect(torrent.infohashV1, isNull);
    });

    test('does without the version 1 field', () async {
      final torrent = await _one({}, without: {'infohash_v1'});

      expect(torrent.hash, _hash(1));
      expect(torrent.infohashV1, isNull);
    });
  });

  group('figures', () {
    test('reads the progress, speed and time remaining', () async {
      final torrent = await _one({
        'progress': 0.5273,
        'dlspeed': 1048576,
        'eta': 300,
        'state': 'downloading',
      });

      expect(torrent.progress, 0.5273);
      expect(torrent.downSpeed, 1048576);
      expect(torrent.eta, const Duration(seconds: 300));
      expect(torrent.state, DownloadState.downloading);
    });

    test('reads a whole number of progress', () async {
      expect((await _one({'progress': 1})).progress, 1.0);
    });

    test('keeps the progress within 0 to 1', () async {
      expect((await _one({'progress': 1.0000001})).progress, 1.0);
      expect((await _one({'progress': -0.1})).progress, 0.0);
    });

    test('has no estimate without the field', () async {
      expect((await _one({}, without: {'eta'})).eta, isNull);
    });

    test('has no estimate for a finished torrent', () async {
      final torrent = await _one({
        'progress': 1,
        'state': 'stalledUP',
        'eta': 3600,
      });

      expect(torrent.eta, isNull);
    });

    test('has no estimate when qBittorrent has none', () async {
      expect((await _one({'eta': 8640000})).eta, isNull);
    });

    test('ignores fields it does not know', () async {
      final torrent = await _one({
        'someFutureField': {'a': 1},
      });

      expect(torrent.hash, _hash(1));
    });
  });

  group('states', () {
    final states = <String, Object>{
      'downloading': DownloadState.downloading,
      'forcedDL': DownloadState.downloading,
      'metaDL': DownloadState.downloading,
      'forcedMetaDL': DownloadState.downloading,
      'stalledDL': DownloadState.stalled,
      'queuedDL': DownloadState.queued,
      'queuedUP': DownloadState.completed,
      'pausedDL': DownloadState.paused,
      'stoppedDL': DownloadState.paused,
      'pausedUP': DownloadState.completed,
      'stoppedUP': DownloadState.completed,
      'uploading': DownloadState.seeding,
      'forcedUP': DownloadState.seeding,
      'stalledUP': DownloadState.seeding,
      'checkingDL': DownloadState.checking,
      'checkingUP': DownloadState.checking,
      'checkingResumeData': DownloadState.checking,
      'allocating': DownloadState.processing,
      'moving': DownloadState.processing,
      'error': DownloadState.error,
      'missingFiles': DownloadState.error,
      'unknown': DownloadState.unknown,
      'someFutureState': DownloadState.unknown,
    };
    for (final MapEntry(key: wire, value: state) in states.entries) {
      test('maps $wire', () async {
        expect((await _one({'state': wire})).state, state);
      });
    }

    test('does not know a torrent without a state', () async {
      final torrent = await _one({}, without: {'state'});

      expect(torrent.state, DownloadState.unknown);
    });
  });

  group('answers', () {
    test('reads a client with no torrents', () async {
      final result = await _progress(_listing(_full({})));

      expect(valueOf(result), isEmpty);
    });

    final unreadable = {
      'a list': '[]',
      'a text': '"Ok."',
      'JSON that breaks off': '{"rid":1,"torrents":{"abc',
      'torrents that are a list': '{"rid":1,"torrents":[1]}',
      'a torrent that is not an object': '{"rid":1,"torrents":{"a":1}}',
      'no rid': '{"torrents":{}}',
    };
    for (final MapEntry(key: name, value: body) in unreadable.entries) {
      test('cannot understand $name', () async {
        expect(
          await _failure(ok(body, type: 'application/json')),
          isA<MalformedResponse>(),
        );
      });
    }

    test('recognises a login page without a content type', () async {
      expect(
        await _failure(ok(loginPage, type: null)),
        isA<ProxyInterception>(),
      );
    });
  });

  group('failures', () {
    test('reports a rejected API key', () async {
      final failure = await _failure(
        error(const Forbidden(), status: 403, body: 'Forbidden'),
        authKind: AuthKind.apiKey,
      );

      expect(failure, isA<AuthFailed>());
    });

    test('names what a 401 may mean', () async {
      final failure = await _failure(
        error(const AuthFailed(), status: 401, body: 'Unauthorized'),
        authKind: AuthKind.apiKey,
      );

      expect(failure, isUnauthorized);
    });

    test('passes on a refusal of a signed-in account', () async {
      final failure = await _failure(
        error(const Forbidden(), status: 403, body: 'Forbidden'),
      );

      expect(failure, isA<Forbidden>());
    });

    for (final failure in <ServiceFailure>[
      const Unreachable(),
      const ServerError(statusCode: 500),
    ]) {
      test('passes on ${failure.runtimeType}', () async {
        expect(await _failure(error(failure)), same(failure));
      });
    }
  });
}
