import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servarr/servarr.dart';

import 'manage_support.dart';
import 'support.dart';

final _searches = [
  (radarr, <String, int>{'movieId': 1}, 'manage_releases'),
  (sonarr, <String, int>{'episodeId': 1}, 'manage_releases'),
  (
    sonarr,
    <String, int>{'seriesId': 1, 'seasonNumber': 1},
    'manage_releases_season',
  ),
];

ServarrClient _bare(FakeServer server) => ServarrClient(
  server,
  apiPath: 'api/v3',
  includeUnknownParameter: '',
  refs: (_) => (item: null, parent: null),
);

Release _unmatched(Map<String, int> target) => Release(
  guid: _picked.guid,
  indexerId: _picked.indexerId,
  indexer: _picked.indexer,
  title: _picked.title,
  protocol: _picked.protocol,
  size: _picked.size,
  ageHours: _picked.ageHours,
  rawJson: const {'downloadAllowed': false},
  searchTarget: target,
  downloadAllowed: false,
);

Map<String, int> _target(Service service) =>
    service == radarr ? const {'movieId': 1} : const {'episodeId': 1};

Future<List<Release>> _releases(
  Service service,
  Object? body, [
  Map<String, int>? target,
]) => value(
  service
      .client(routes({'GET release': Reply.json(body)}))
      .releases(target ?? _target(service)),
);

Future<Release> _release(
  Service service, [
  Map<String, Object?> changes = const {},
  List<String> without = const [],
]) async {
  final record = service.list('manage_releases').first
    ..addAll(changes)
    ..removeWhere((key, _) => without.contains(key));
  return (await _releases(service, [record])).single;
}

const _picked = Release(
  guid: 'http://redacted.invalid/9',
  indexerId: 2,
  indexer: 'Example',
  title: 'Some.Release-GRP',
  protocol: DownloadProtocol.torrent,
  size: 1,
  ageHours: 1,
  rawJson: {
    'guid': 'http://redacted.invalid/9',
    'indexerId': 2,
    'downloadUrl': 'redacted',
  },
);

void main() {
  for (final (service, target, fixture) in _searches) {
    group('${service.name} search by ${target.keys.join(' and ')}', () {
      test('asks for the releases of the target alone', () async {
        final server = routes({
          'GET release': Reply.json(service.fixture(fixture)),
        });

        await value(service.client(server).releases(target));

        final request = server.requests.single;
        expect(request.method, HttpMethod.get);
        expect(request.path, 'api/v3/release');
        expect(request.query, {
          for (final MapEntry(:key, :value) in target.entries) key: ['$value'],
        });
        expect(request.body, isNull);
        expect(request.timeout, const Duration(minutes: 2));
      });

      test('maps every release in the server\'s order', () async {
        final records = service.list(fixture);

        final releases = await _releases(
          service,
          service.fixture(fixture),
          target,
        );

        expect(releases, hasLength(records.length));
        for (final (index, release) in releases.indexed) {
          final record = records[index];
          final quality =
              (record['quality']! as JsonObject)['quality']! as JsonObject;
          expect(release.guid, record['guid']);
          expect(release.indexerId, record['indexerId']);
          expect(release.indexer, record['indexer']);
          expect(release.title, record['title']);
          expect(release.protocol.name, record['protocol']);
          expect(release.size, record['size']);
          expect(release.ageHours, record['ageHours']);
          expect(release.quality?.id, quality['id']);
          expect(release.quality?.name, quality['name']);
          expect(release.score, record['customFormatScore']);
          expect(release.seeders, record['seeders']);
          expect(release.leechers, record['leechers']);
          expect(release.rejections, record['rejections']);
          expect([
            for (final language in release.languages)
              {'id': language.id, 'name': language.name},
          ], record['languages']);
          expect(release.rawJson, record);
          expect(release.searchTarget, target);
          expect(release.downloadAllowed, record['downloadAllowed']);
        }
      });

      test('grabs every release found, matched or not', () async {
        final found = await _releases(
          service,
          service.fixture(fixture),
          target,
        );
        expect(found.map((r) => r.rawJson['downloadAllowed']).toSet(), {
          true,
          false,
        });

        for (final release in found) {
          final allowed = release.rawJson['downloadAllowed']! as bool;
          final server = FakeServer((request) {
            final sent = sentBody(request)! as JsonObject;
            return allowed || target.keys.every(sent.containsKey)
                ? Reply.json(sent)
                : refusal(404, 'Will need to be manually provided');
          });

          await value(service.client(server).grab(release));

          expect(sentBody(server.requests.single), {
            'guid': release.guid,
            'indexerId': release.indexerId,
            if (!allowed) ...target,
          });
        }
      });
    });
  }

  for (final service in services) {
    group('${service.name} releases', () {
      test('keeps rejected releases, with their reasons', () async {
        final releases = await _releases(
          service,
          service.fixture('manage_releases'),
        );

        expect(releases.any((release) => release.rejections.isEmpty), isTrue);
        expect(
          releases.any((release) => release.rejections.isNotEmpty),
          isTrue,
        );
      });

      test('has no seeders or leechers for Usenet', () async {
        final releases = await _releases(
          service,
          service.fixture('manage_releases'),
        );

        final usenet = releases.where(
          (release) => release.protocol == DownloadProtocol.usenet,
        );
        expect(usenet, isNotEmpty);
        for (final release in usenet) {
          expect(release.seeders, isNull);
          expect(release.leechers, isNull);
        }
        expect(releases.any((release) => release.seeders == 0), isTrue);
      });

      test('reads a custom format score', () async {
        final releases = await _releases(
          service,
          service.fixture('manage_releases'),
        );

        expect(releases.map((release) => release.score), contains(25));
      });

      if (service == sonarr) {
        group('numbering, hand-made records', () {
          test('is none for a release without absolute numbers', () async {
            expect((await _release(service)).numbering, isNull);
          });

          test('has no season for an absolute-only release', () async {
            final release = await _release(service, {
              'seasonNumber': 0,
              'episodeNumbers': <int>[],
              'absoluteEpisodeNumbers': [2],
              'fullSeason': false,
              'special': false,
            });

            expect(release.numbering?.seasonNumber, isNull);
            expect(release.numbering?.absoluteEpisodeNumbers, [2]);
          });

          test('keeps season 0 of a special', () async {
            final release = await _release(service, {
              'seasonNumber': 0,
              'episodeNumbers': [3],
              'absoluteEpisodeNumbers': [2],
              'special': true,
            });

            expect(release.numbering?.seasonNumber, 0);
            expect(release.numbering?.episodeNumbers, [3]);
          });

          test('keeps season 0 of a full season of Specials', () async {
            final release = await _release(service, {
              'seasonNumber': 0,
              'episodeNumbers': <int>[],
              'absoluteEpisodeNumbers': [1, 2],
              'fullSeason': true,
            });

            expect(release.numbering?.seasonNumber, 0);
            expect(release.numbering?.fullSeason, isTrue);
          });

          test('keeps the season of a release that has one', () async {
            final release = await _release(service, {
              'absoluteEpisodeNumbers': [105],
            });

            expect(release.numbering?.seasonNumber, 1);
            expect(release.numbering?.fullSeason, isTrue);
          });
        });
      }

      test('reads a protocol it does not know as unknown', () async {
        final release = await _release(service, {'protocol': 'carrierPigeon'});

        expect(release.protocol, DownloadProtocol.unknown);
      });

      test('lists a release that says little', () async {
        final release = await _release(service, const {}, [
          'quality',
          'languages',
          'customFormatScore',
          'seeders',
          'leechers',
          'rejections',
        ]);

        expect(release.quality, isNull);
        expect(release.languages, isEmpty);
        expect(release.score, 0);
        expect(release.seeders, isNull);
        expect(release.leechers, isNull);
        expect(release.rejections, isEmpty);
      });

      test('finds nothing', () async {
        expect(await _releases(service, <Object?>[]), isEmpty);
      });

      test('asks nothing without a target', () async {
        final server = routes({'GET release': Reply.json(<Object?>[])});

        expect(
          await failure(service.client(server).releases(const {})),
          isA<Validation>(),
        );
        expect(server.requests, isEmpty);
      });

      for (final field in ['guid', 'indexerId']) {
        test('cannot understand a release without $field', () async {
          final record = service.list('manage_releases').first..remove(field);
          final server = routes({
            'GET release': Reply.json([record]),
          });

          expect(
            await failure(service.client(server).releases(_target(service))),
            isA<MalformedResponse>(),
          );
        });
      }
    });

    group('${service.name} grab', () {
      test('names the release by its indexer and guid alone', () async {
        final server = routes({
          'POST release': Reply.json({'guid': _picked.guid, 'indexerId': 2}),
        });

        await value(service.client(server).grab(_picked));

        final request = server.requests.single;
        expect(request.method, HttpMethod.post);
        expect(request.path, 'api/v3/release');
        expect(request.query, isEmpty);
        expect(sentBody(request), {'guid': _picked.guid, 'indexerId': 2});
      });

      test('grabs a release the server would not grab itself', () async {
        final releases = await _releases(
          service,
          service.fixture('manage_releases'),
        );
        final rejected = releases.firstWhere(
          (release) =>
              release.rejections.isNotEmpty &&
              release.rawJson['downloadAllowed'] == true,
        );
        final server = routes({'POST release': Reply.json(rejected.rawJson)});

        await value(service.client(server).grab(rejected));

        expect(sentBody(server.requests.single), {
          'guid': rejected.guid,
          'indexerId': rejected.indexerId,
        });
      });

      test('keeps the target as it was searched', () async {
        final target = Map.of(_target(service));
        final found = await _releases(
          service,
          service.fixture('manage_releases'),
          target,
        );

        target.clear();

        expect(found.first.searchTarget, _target(service));
      });

      for (final (name, found, sent) in [
        (
          'season 0 for a release of the specials',
          _unmatched(const {'seriesId': 2, 'seasonNumber': 0}),
          {'seriesId': 2, 'seasonNumber': 0},
        ),
        (
          'no field of the target that would change the grab',
          _unmatched(const {
            'movieId': 1,
            'downloadClientId': 3,
            'shouldOverride': 1,
            'indexerId': 9,
          }),
          {'movieId': 1},
        ),
        ('two fields without a target', _unmatched(const {}), <String, int>{}),
        (
          'two fields when the server does not say it could not match',
          const Release(
            guid: 'http://redacted.invalid/9',
            indexerId: 2,
            indexer: 'Example',
            title: 'Some.Release-GRP',
            protocol: DownloadProtocol.torrent,
            size: 1,
            ageHours: 1,
            rawJson: {},
            searchTarget: {'movieId': 1},
          ),
          <String, int>{},
        ),
      ]) {
        test('sends $name', () async {
          final server = routes({'POST release': Reply.json(found.rawJson)});

          await value(service.client(server).grab(found));

          expect(sentBody(server.requests.single), {
            'guid': found.guid,
            'indexerId': 2,
            ...sent,
          });
        });
      }

      for (final (name, reply, expected) in [
        (
          'a release the server no longer holds',
          refusal(
            404,
            "Couldn't find requested release in cache, try searching again",
          ),
          isA<NotFound>(),
        ),
        (
          'a release the server cannot match',
          refusal(
            404,
            'Unable to find matching movie, will need to be manually provided',
          ),
          isA<NotFound>(),
        ),
        (
          'a missing download client',
          refusal(500, "Usenet Download client isn't configured yet"),
          isA<ServerError>(),
        ),
        (
          'an indexer that did not give the release',
          refusal(409, 'Getting release from indexer failed'),
          isA<Conflict>(),
        ),
      ]) {
        test('reports $name and is sent once', () async {
          final server = routes({'POST release': reply});

          expect(await failure(service.client(server).grab(_picked)), expected);
          expect(server.requests, hasLength(1));
        });
      }
    });
  }

  group('a failed search', () {
    final failures = <String, (Answer, Type)>{
      ...transportFailures,
      'an unknown item': (
        refusal(500, 'Movie with ID 999 does not exist'),
        ServerError,
      ),
      'JSON that breaks off': (
        const Reply(200, '[{"guid":'),
        MalformedResponse,
      ),
      'JSON of another shape': (const Reply(200, '{}'), MalformedResponse),
    };

    for (final MapEntry(key: cause, value: (answer, expected))
        in failures.entries) {
      test('reports $cause', () async {
        final server = FakeServer.always(answer);

        final result = await failure(
          radarr.client(server).releases(const {'movieId': 1}),
        );

        expect(result.runtimeType, expected);
        expect(server.requests.length, inInclusiveRange(1, 2));
      });
    }
  });

  group('a failed grab', () {
    final failures = <String, (Answer, Type)>{
      ...writeFailures,
      'an answer that breaks off': (
        const Reply(200, '{"guid":'),
        OutcomeUnknown,
      ),
      'an answer without a release': (const Reply(200, '[]'), OutcomeUnknown),
    };

    for (final MapEntry(key: cause, value: (answer, expected))
        in failures.entries) {
      test('reports $cause and is sent once', () async {
        final server = FakeServer.always(answer);

        final result = await failure(radarr.client(server).grab(_picked));

        expect(result.runtimeType, expected);
        expect(server.requests, hasLength(1));
      });
    }
  });

  group('a grab through search', () {
    test('adds the download client only when one is given', () async {
      final server = routes({
        'POST search': Reply.json({'guid': _picked.guid, 'indexerId': 2}),
      });

      await value(
        _bare(server).grab(_picked, path: 'search', downloadClientId: 5),
      );
      await value(_bare(server).grab(_picked, path: 'search'));

      expect(
        [for (final request in server.requests) sentBody(request)],
        [
          {'guid': _picked.guid, 'indexerId': 2, 'downloadClientId': 5},
          {'guid': _picked.guid, 'indexerId': 2},
        ],
      );
    });

    test('sends a bulk grab as a list of guid and indexer', () async {
      final other = Release(
        guid: 'http://redacted.invalid/10',
        indexerId: 3,
        indexer: 'Example',
        title: 'Other',
        protocol: DownloadProtocol.usenet,
        size: 1,
        ageHours: 1,
        rawJson: const {'downloadUrl': 'redacted'},
      );
      final server = routes({
        'POST search/bulk': Reply.json([
          {'guid': other.guid, 'indexerId': 3},
          {'guid': 'http://redacted.invalid/unasked', 'indexerId': 3},
        ]),
      });

      final grabbed = await value(_bare(server).grabBulk([_picked, other]));

      final request = server.requests.single;
      expect(request.method, HttpMethod.post);
      expect(request.path, 'api/v3/search/bulk');
      expect(request.query, isEmpty);
      expect(sentBody(request), [
        {'guid': _picked.guid, 'indexerId': 2},
        {'guid': other.guid, 'indexerId': 3},
      ]);
      expect(grabbed, {other.key});
    });

    test('sends nothing for no release or for one listed twice', () async {
      final server = routes({});

      expect(await failure(_bare(server).grabBulk([])), isA<Validation>());
      expect(
        await failure(_bare(server).grabBulk([_picked, _picked])),
        isA<Validation>(),
      );
      expect(server.requests, isEmpty);
    });

    for (final MapEntry(key: cause, value: (answer, expected)) in {
      ...writeFailures,
      'an answer that breaks off': (
        const Reply(200, '[{"guid":'),
        OutcomeUnknown,
      ),
      'an answer that is no list': (const Reply(200, '{}'), OutcomeUnknown),
    }.entries) {
      test('reports $cause of a bulk grab and sends once', () async {
        final server = FakeServer.always(answer);

        final result = await failure(_bare(server).grabBulk([_picked]));

        expect(result.runtimeType, expected);
        expect(server.requests, hasLength(1));
      });
    }
  });
}
