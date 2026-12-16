import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../sanitize_fixture.dart';

const _secrets = [
  'fakefakefakefakefakefakefake0000',
  'FAKE-token-not-real',
  'hunter2-fake',
  'correcthorsefake',
  'SID=fake-session-value; path=/',
  'Bearer fake-bearer-value',
  'Basic ZmFrZS11c2VyOmZha2UtcGFzcw==',
  'ZmFrZS1hcGkta2V5LW5vdC1yZWFs',
  'fake%2Dapi%2Dkey',
  '{"apiKey":"FAKE-nested-json-key"}',
  'http://fakeuser:fakepass@nas.invalid:8989/sonarr',
  'https://indexer.example/api?apikey=fake-query-key&t=search',
  'magnet:?xt=urn:btih:fake&tr=udp://tracker.example/fakepasskey',
  '//nas.invalid/share',
  '/MediaCover/1/poster.jpg?apikey=fake-cover-key',
  'nas.invalid',
  'fakehostname',
  'my-nas.local:7878',
  '192.0.2.17',
  '10.0.0.1',
  '192.168.100.200',
  '2001:db8::dead:beef',
  'fe80::1%eth0',
  '02:00:5e:10:00:01',
  '/home/fakeperson/media/Some Film (2001)/film.mkv',
  r'C:\Users\FakePerson\Downloads\film.mkv',
  r'\\FAKENAS\media\film.mkv',
  '~/fakeperson/media',
  'fakeperson@mail.example',
  'fakeperson',
  'Fake Person',
  'FakePerson',
  'Connection to fakehostname refused for fakeperson',
];

String _sanitize(Object? json) =>
    jsonEncode(FixtureSanitizer().sanitizeJson(json));

Iterable<String> _strings(Object? json) sync* {
  if (json is String) yield json;
  if (json is List<Object?>) {
    for (final item in json) {
      yield* _strings(item);
    }
  }
  if (json is Map<String, Object?>) {
    yield* json.keys;
    for (final value in json.values) {
      yield* _strings(value);
    }
  }
}

void _expectNoSecrets(Object? input) {
  final output = FixtureSanitizer().sanitizeJson(input);
  for (final out in _strings(output)) {
    for (final secret in _secrets) {
      expect(out, isNot(contains(secret)));
    }
    expect(out.toLowerCase(), isNot(contains('fake')));
  }
}

void main() {
  test('keeps the words of a Readarr import list', () {
    for (final (field, word) in [
      ('listType', 'goodreads'),
      ('listType', 'hardcover'),
      ('shouldMonitor', 'specificBook'),
      ('shouldMonitor', 'entireAuthor'),
    ]) {
      expect(FixtureSanitizer().sanitizeJson({field: word}), {field: word});
    }
  });

  test('keeps the connection and ratio of a qBittorrent server state', () {
    final state = {
      'connection_status': 'firewalled',
      'global_ratio': '1.24',
      'last_external_address_v4': '203.0.113.9',
    };

    final out =
        FixtureSanitizer().sanitizeJson({'server_state': state})!
            as Map<String, Object?>;
    final kept = out['server_state']! as Map<String, Object?>;

    expect(kept['connection_status'], 'firewalled');
    expect(kept['global_ratio'], '1.24');
    expect(kept['last_external_address_v4'], isNot('203.0.113.9'));
    for (final (field, value) in [
      ('connection_status', 'my-nas.local'),
      ('connection_status', '192.0.2.17'),
      ('global_ratio', '192.0.2.17'),
      ('global_ratio', 'fakeperson'),
    ]) {
      final hidden =
          FixtureSanitizer().sanitizeJson({field: value})!
              as Map<String, Object?>;
      expect(hidden[field], isNot(value));
    }
  });

  group('secrets do not survive', () {
    const fields = [
      'apiKey',
      'password',
      'cookie',
      'host',
      'path',
      'userName',
      'email',
      'status',
      'state',
      'type',
      'source',
      'name',
      'title',
      'message',
      'value',
      'protocol',
      'eventType',
      'commandName',
      'mode',
      'result',
      'version',
      'appVersion',
      'imdbId',
      'code2',
      'hash',
      'downloadId',
      'guid',
      'url',
      'remoteUrl',
      'posterPath',
      'added',
      'timeleft',
      'zzz',
      'x_y',
      'Weird',
      'tmdbId',
      'id',
      'quality',
      'year',
      'forced',
      'hearing_impaired',
      'hi',
      'original_format',
      'language',
      'originalLanguage',
      'airTime',
      'runTime',
      'finaleType',
      'appName',
      'errorCode',
      'propertyName',
      'reason',
      'releaseSource',
      'releaseType',
      'indexerFlags',
      'certification',
      'audioCodec',
      'videoCodec',
      'resolution',
      'audioLanguages',
      'subtitles',
      'matches',
      'timestamp',
      'parsed_timestamp',
      'score',
      'episode_number',
      'sortKey',
      'size',
      'age',
      'isbn13',
      'privacy',
      'syncLevel',
      'implementation',
      'implementationName',
      'secondaryTypes',
      'severity',
      'iso_3166_1',
      'iso_639_1',
    ];

    for (final field in fields) {
      test('in a field called $field', () {
        for (final secret in _secrets) {
          _expectNoSecrets({field: secret});
          _expectNoSecrets({
            field: [secret],
          });
          _expectNoSecrets({
            'outer': [
              {
                field: {'deeper': secret},
              },
            ],
          });
        }
      });
    }

    test('as a bare string or list', () {
      _expectNoSecrets(_secrets);
      for (final secret in _secrets) {
        _expectNoSecrets(secret);
      }
    });

    test('as object keys', () {
      final shaped = RegExp(r'^[A-Za-z_]\w*$');
      final keys = _secrets.where((s) => !shaped.hasMatch(s));
      _expectNoSecrets({for (final key in keys) key: 1});
      _expectNoSecrets({
        'trackers': {for (final key in keys) key: true},
      });
    });

    test('as keys that look like tokens or are very long', () {
      final out = _sanitize({
        'a1b2c3d4e5f6a7b8': 1,
        'abcdefghijklmnopqrstuvwxyzabcdefghijklmnopq': 2,
      });
      expect(out, '{"redactedKey1":1,"redactedKey2":2}');
    });

    test('when text surrounds a harmless shape', () {
      for (final value in [
        '2020-01-01 fakeperson',
        'fakeperson\n2020-01-01',
        '2020-01-01\nfakeperson',
        '00:10:00 nas.invalid',
        '1.2.3-fakeperson',
        '/MediaCover/1/poster.jpg\nfakeperson',
      ]) {
        for (final field in ['added', 'version', 'url']) {
          _expectNoSecrets({field: value});
        }
      }
    });

    test('in a Bazarr image path keeps the numbered covers only', () {
      for (final url in [
        '/images/series/MediaCover/7/poster-250.jpg',
        '/images/movies/MediaCover/9/poster-500.jpg?lastWrite=639000000000000000',
      ]) {
        expect(FixtureSanitizer().sanitizeJson({'poster': url}), {
          'poster': url,
        });
      }
      for (final url in [
        '/images/series/fakeperson/MediaCover/7/poster-250.jpg',
        '/images/other/MediaCover/7/poster-250.jpg',
        '/images/series/MediaCover/7/fakeperson.jpg',
        'http://nas.invalid/images/series/MediaCover/7/poster-250.jpg',
        '/images/series/MediaCover/7/poster-250.jpg?apikey=fake-cover-key',
      ]) {
        final out = _sanitize({'poster': url});
        expect(out, isNot(contains('fake')), reason: url);
        expect(out, isNot(contains('nas.invalid')), reason: url);
      }
    });

    test('in a cover URL whose hash has any other shape', () {
      const hash = '0123456789abcdef0123';
      for (final query in [
        'h=',
        'h=fakeperson',
        'h=fake-cover-key',
        'h=0123456789abcdef012',
        'h=0123456789abcdef01234',
        'h=0123456789abcdef0123456789abcdef',
        'h=0123456789ABCDEF0123',
        'h=0123456789abcdefg123',
        'h=$hash&apikey=fake-cover-key',
        'apikey=fake-cover-key&h=$hash',
        'h=$hash&lastWrite=1',
        'lastWrite=1&h=$hash',
        'h=$hash#fakeperson',
        'h=$hash\nfakeperson',
        'h=$hash\n',
        'H=$hash',
        'hash=$hash',
        'apikey=$hash',
      ]) {
        final url = '/MediaCover/1/poster.jpg?$query';
        expect(FixtureSanitizer().sanitizeJson({'url': url}), {
          'url': startsWith('/redacted/'),
        }, reason: url);
      }
      for (final url in [
        'http://nas.invalid/MediaCover/1/poster.jpg?h=$hash',
        '/fakeperson/MediaCover/1/poster.jpg?h=$hash',
        '/MediaCover/1/fakeperson.jpg?h=$hash',
        '/other/poster.jpg?h=$hash',
      ]) {
        final out = _sanitize({'url': url});
        expect(out, isNot(contains(hash)), reason: url);
        expect(out, isNot(contains('fake')), reason: url);
      }
    });

    test('as an IPv4 address in a version field', () {
      for (final ip in ['10.0.0.1', '192.168.1.20', 'v192.0.2.1']) {
        expect(_sanitize({'version': ip}), isNot(contains(ip)));
        expect(() => FixtureSanitizer().sanitize(ip), _refuses);
      }
    });

    test('as enum words inside a private field', () {
      expect(
        _sanitize({
          'password': {'type': 'warning', 'since': '2020-01-01'},
        }),
        '{"password":{"type":"redacted","since":"redacted"}}',
      );
    });
  });

  group('private numbers', () {
    test('are zeroed by field name, however it is written', () {
      for (final field in [
        'password',
        'api_key',
        'ApiKey',
        'X-Api-Key',
        'port',
        'sslPort',
        'SSL_PORT',
        'pin',
        'plexId',
        'telegramChatId',
        'discordId',
        'uid',
        'jellyfinUserId',
        'ipAddress',
        'latitude',
        'authToken',
        'key',
      ]) {
        final out = FixtureSanitizer().sanitizeJson({field: 4242});
        expect((out! as Map<String, Object?>).values.single, 0, reason: field);
      }
    });

    test('are zeroed inside a private object', () {
      expect(
        _sanitize({
          'credentials': [
            {'id': 4242},
          ],
        }),
        '{"credentials":[{"id":0}]}',
      );
    });

    test('are zeroed in name and value settings', () {
      expect(_sanitize({'Name': 'x', 'Value': 4242}), isNot(contains('4242')));
      expect(
        _sanitize({
          'fields': [
            {'name': 'seedLimit', 'value': 4242},
            {
              'name': 'x',
              'value': [4242],
            },
          ],
        }),
        isNot(contains('4242')),
      );
    });
  });

  group('what contract tests need', () {
    test('keeps structure, numbers, booleans and null', () {
      const input = {
        'id': 7,
        'sizeleft': 1.5,
        'monitored': true,
        'importMode': 3,
        'report': 4,
        'overview': null,
        'title': '',
        'ratings': {'votes': 10, 'value': 7.5},
        'seasons': {'1': 2},
        'tags': <Object?>[],
      };
      expect(FixtureSanitizer().sanitizeJson(input), input);
    });

    test('keeps harmless strings in their fields', () {
      const input = {
        'added': '2024-03-01T10:11:12.345Z',
        'airDate': '2024-03-01',
        'timeleft': '1.02:03:04',
        'version': '4.0.15.2941',
        'appVersion': '5.3.1',
        'imdbId': 'tt0000001',
        'code2': 'en',
        'protocol': 'torrent',
        'state': 'stalledUP',
        'trackedDownloadState': 'importPending',
        'source': 'IndexerStatusCheck',
        'type': 'warning',
        'url': '/MediaCover/12/poster-500.jpg?lastWrite=638000000000000000',
      };
      expect(FixtureSanitizer().sanitizeJson(input), input);
    });

    test('keeps the kind and monitor words of an import list', () {
      const input = {
        'listType': 'lastFm',
        'shouldMonitor': 'specificAlbum',
        'monitorNewItems': 'new',
      };
      expect(FixtureSanitizer().sanitizeJson(input), input);
    });

    test('hides the name of an import list', () {
      final output =
          FixtureSanitizer().sanitizeJson({
                'listType': 'spotify',
                'name': 'My private list',
              })!
              as Map<String, Object?>;
      expect(output['listType'], 'spotify');
      expect(output['name'], isNot('My private list'));
    });

    test('keeps cover URLs with either cache buster or none', () {
      for (final url in [
        '/MediaCover/1/poster.jpg?h=0123456789abcdef0123',
        '/MediaCover/12/fanart-360.jpg?h=ffffffffffffffffffff',
        '/MediaCover/3/clearlogo.png?h=00000000000000000000',
        '/MediaCover/Albums/4/cover.jpg?lastWrite=638000000000000000',
        '/MediaCover/1/banner.jpg',
      ]) {
        expect(FixtureSanitizer().sanitizeJson({'url': url}), {'url': url});
      }
    });

    test('keeps what Bazarr manual search results are sent back with', () {
      Map<String, Object?> result(String language) => {
        'forced': 'False',
        'hearing_impaired': 'True',
        'hi': 'False',
        'original_format': 'False',
        'language': language,
        'score': 96.5,
      };
      final input = {
        'data': [
          for (final language in ['en', 'eng', 'en:hi', 'fr:forced', 'pt-BR'])
            result(language),
          result('zh-Hant'),
        ],
      };
      expect(FixtureSanitizer().sanitizeJson(input), input);
      for (final format in ['0', '1']) {
        final old = {'original_format': format};
        expect(FixtureSanitizer().sanitizeJson(old), old);
      }
    });

    test('keeps what qBittorrent says of its build, and hides the rest', () {
      final build = {
        'bitness': 64,
        'boost': '1.92.0',
        'libtorrent': '2.1.3.0',
        'openssl': '4.1.0',
        'platform': 'linux',
        'qt': '6.12.1',
        'zlib': '1.3.2',
      };
      expect(FixtureSanitizer().sanitizeJson(build), build);
      final other = FixtureSanitizer().sanitizeJson({
        'qt': 'my-host.lan',
        'libtorrent': '10.0.0.5 ',
        'zlib': '/data/x',
        'platform': 'nas.home.lan',
        'boost': 'x.1.2',
      })!;
      for (final value in (other as Map<String, Object?>).values) {
        expect(value, matches(r'^/?redacted'));
      }
    });

    test('hides an address-shaped value in a qBittorrent build field', () {
      for (final key in ['qt', 'libtorrent', 'boost', 'openssl', 'zlib']) {
        for (final value in ['203.0.113.7', '10.0.0.5', '1.1.1.1', '2.1.3.7']) {
          final out = FixtureSanitizer().sanitizeJson({key: value})!;
          expect((out as Map<String, Object?>)[key], isNot(value));
        }
      }
      expect(FixtureSanitizer().sanitizeJson({'libtorrent': '2.0.10.0'}), {
        'libtorrent': '2.0.10.0',
      });
    });

    test('keeps the id, kind and time of a qBittorrent log line only', () {
      final input = {
        'id': 3,
        'message': 'Torrent: "Some Show" from 10.0.0.5',
        'timestamp': 1796992214,
        'type': 4,
      };
      expect(FixtureSanitizer().sanitizeJson(input), {
        'id': 3,
        'message': 'redacted-1',
        'timestamp': 1796992214,
        'type': 4,
      });
    });

    test('keeps those values in their own fields and spelling only', () {
      for (final input in [
        {'title': 'True'},
        {'forced': 'true'},
        {'language': 'en:nas'},
        {'language': 'English (US)'},
        {'airTime': '25:00'},
        {'title': '21:00'},
        {'runTime': '42:75'},
        {'originalLanguage': 'nas1'},
        {'type': 'webrip.local'},
      ]) {
        expect(FixtureSanitizer().sanitizeJson(input), {
          input.keys.single: 'redacted-1',
        }, reason: '$input');
      }
    });

    test('keeps times and the original language', () {
      for (final input in [
        {'airTime': '21:00'},
        {'runTime': '42:15'},
        {'runTime': '5:07'},
        {'runTime': '1:02:03'},
        {'originalLanguage': 'en'},
      ]) {
        expect(FixtureSanitizer().sanitizeJson(input), input);
      }
    });

    test('keeps enum words of releases, credits, episodes and history', () {
      const words = {
        'source': ['webRip', 'webrip'],
        'modifier': ['screener'],
        'type': ['permanent', 'temporary', 'cast', 'crew'],
        'finaleType': ['series', 'season', 'midseason'],
        'eventType': [
          'artistFolderImported',
          'trackFileRetagged',
          'bookFileRetagged',
          'indexerInfo',
        ],
      };
      for (final MapEntry(key: field, value: values) in words.entries) {
        for (final word in values) {
          expect(FixtureSanitizer().sanitizeJson({field: word}), {field: word});
        }
      }
    });

    test('keeps the general shape of what it replaces', () {
      expect(
        FixtureSanitizer().sanitizeJson([
          'http://nas.invalid/a.JPG',
          'https://nas.invalid/a?token=x',
          'fakeperson@mail.example',
          '/home/fakeperson/a.mkv',
          r'C:\media\a.srt',
          r'\\nas\share',
          'Fake Person',
          'secret.fakeperson',
        ]),
        [
          'http://redacted.invalid/1.jpg',
          'https://redacted.invalid/2',
          'user3@redacted.invalid',
          '/redacted/4.mkv',
          r'C:\redacted\5.srt',
          r'\\redacted.invalid\6',
          'redacted-7',
          'redacted-8',
        ],
      );
    });

    test('gives equal values equal placeholders, across documents', () {
      final sanitizer = FixtureSanitizer();
      expect(sanitizer.sanitizeJson(['a b', 'c d']), [
        'redacted-1',
        'redacted-2',
      ]);
      expect(sanitizer.sanitizeJson('c d'), 'redacted-2');
    });

    test('keeps download ids matching torrent hashes', () {
      final hash = '1234567890' * 3 + 'aabbccddee';
      final sanitizer = FixtureSanitizer();
      final queue =
          sanitizer.sanitizeJson({'downloadId': hash.toUpperCase()})!
              as Map<String, Object?>;
      final torrent =
          sanitizer.sanitizeJson({'hash': hash, 'infohash_v1': hash})!
              as Map<String, Object?>;
      final fake = torrent['hash']! as String;
      expect(fake, isNot(hash));
      expect(fake, matches(r'^[0-9a-f]{40}$'));
      expect(torrent['infohash_v1'], fake);
      expect(queue['downloadId'], fake.toUpperCase());
    });

    test('keeps hashes used as keys and in removal lists in step', () {
      final hash = '1234567890' * 3 + 'aabbccddee';
      final other = 'fedcba9876' * 4;
      final sanitizer = FixtureSanitizer();
      final answer =
          sanitizer.sanitizeJson({
                'torrents': {
                  hash: {'hash': hash},
                  other: {'state': 'stalledDL'},
                },
                'torrents_removed': [hash, other],
              })!
              as Map<String, Object?>;
      final torrents = answer['torrents']! as Map<String, Object?>;
      final removed = answer['torrents_removed']! as List<Object?>;
      expect(torrents.keys, removed);
      expect(torrents.keys, isNot(contains(hash)));
      expect((torrents[removed.first]! as Map)['hash'], removed.first);
      expect(removed.first, matches(r'^[0-9a-f]{40}$'));
      expect(removed.first, isNot(removed.last));
    });

    test('is stable when run on its own output', () {
      final once = FixtureSanitizer().sanitize(
        jsonEncode({
          'path': '/home/fakeperson/a.mkv',
          'hash': 'f' * 40,
          'a b': 'http://nas.invalid',
          'apiKey': 'FAKE',
        }),
      );
      expect(FixtureSanitizer().sanitize(once), once);
    });

    test('keeps the plain text bodies of qBittorrent', () {
      for (final body in [
        'Ok.',
        'Fails.',
        'Unauthorized',
        'Forbidden',
        'Your IP address has been banned after too many failed authentication '
            'attempts.',
        'v5.1.0',
        'v5.0.0rc1',
        '2.11.4',
      ]) {
        expect(FixtureSanitizer().sanitize('$body\n'), '$body\n');
      }
      expect(FixtureSanitizer().sanitize(''), '');
    });
  });

  group('keeps what contract tests read from', () {
    void unchanged(Object? body) =>
        expect(FixtureSanitizer().sanitizeJson(body), body);

    test('a system status, apart from what describes the server', () {
      const status = {
        'appName': 'Radarr',
        'instanceName': 'Fake Person films',
        'version': '5.27.5.10198',
        'buildTime': '2025-09-01T10:00:00Z',
        'startupPath': '/home/fakeperson/radarr',
        'urlBase': '',
        'osName': 'fakehostname',
        'authentication': 'forms',
        'migrationVersion': 242,
        'runtimeVersion': '8.0.12',
      };
      expect(FixtureSanitizer().sanitizeJson(status), {
        ...status,
        'instanceName': 'redacted-1',
        'startupPath': '/redacted/2',
        'osName': 'redacted-3',
      });
      for (final app in ['Sonarr', 'Lidarr', 'Readarr', 'Prowlarr']) {
        unchanged({'appName': app});
      }
      unchanged({'bazarr_version': '1.5.2', 'sonarr_version': 'unknown'});
    });

    test('Bazarr providers, and redacts a status or a retry in free text', () {
      const providers = {
        'data': [
          {
            'name': 'subf2m',
            'status': 'ConfigurationError',
            'retry': 'in 12 hours',
          },
          {'name': 'tvsubtitles', 'status': 'Good', 'retry': '-'},
          {
            'name': 'opensubtitlescom',
            'status': 'TooManyRequests',
            'retry': 'now',
          },
        ],
      };
      unchanged(providers);
      final redacted = FixtureSanitizer().sanitizeJson({
        'name': 'my private provider',
        'status': 'Login failed for fakeperson',
        'retry': 'at fakehostname',
      });
      expect(redacted, {
        'name': 'redacted-1',
        'status': 'redacted-2',
        'retry': 'redacted-3',
      });
    });

    test('Bazarr refusal texts, and redacts any other bare text', () {
      for (final text in [
        'Subtitles file not found or permission issue.',
        'Subtitles file not found. Path mapping issue?',
        'Episode not found',
        'Movie not found',
        'Episode file not found. Path mapping issue?',
        'Movie file not found. Path mapping issue?',
        'Unable to save subtitles file. Permission or path mapping issue?',
      ]) {
        unchanged(text);
      }
      unchanged({'message': 'Internal Server Error'});
      expect(
        FixtureSanitizer().sanitizeJson({'message': 'Internal Server Error 7'}),
        {'message': 'redacted-1'},
      );
      expect(
        FixtureSanitizer().sanitizeJson('Episode 9 not found'),
        'redacted-1',
      );
    });

    test(
      'the fixed answers of a Seerr retry and issue, and redacts any other',
      () {
        for (final text in [
          'Only failed requests can be retried.',
          'Issue not found.',
        ]) {
          unchanged({'message': text});
        }
        final other =
            FixtureSanitizer().sanitizeJson({
                  'message': 'Issue 17 of someone was not found.',
                })!
                as Map<String, Object?>;
        expect(other['message'], 'redacted-1');
      },
    );

    test(
      'the fixed messages of a qBittorrent tracker, and redacts any other',
      () {
        for (final text in [
          'This torrent is private',
          'Connection refused',
          'timed out',
          'skipping tracker announce (unreachable)',
        ]) {
          unchanged({'msg': text});
        }
        final other =
            FixtureSanitizer().sanitizeJson({
                  'msg': 'Tracker 192.0.2.17 said no',
                })!
                as Map<String, Object?>;
        expect(other['msg'], 'redacted-1');
      },
    );

    test('Bazarr language profiles, and redacts a profile name', () {
      const profiles = [
        {
          'profileId': 1,
          'name': 'redacted-1',
          'cutoff': 2,
          'items': [
            {
              'id': 1,
              'language': 'en',
              'audio_exclude': 'True',
              'hi': 'False',
              'forced': 'True',
            },
          ],
          'mustContain': <Object?>[],
          'mustNotContain': <Object?>[],
          'originalFormat': null,
          'tag': null,
        },
      ];
      unchanged(profiles);
      final redacted = FixtureSanitizer().sanitizeJson({
        'name': 'Grandma kids shows',
        'audio_exclude': 'maybe fakeperson',
      });
      expect(redacted, {'name': 'redacted-1', 'audio_exclude': 'redacted-2'});
    });

    test('add errors', () {
      const error = {
        'propertyName': 'TmdbId',
        'errorMessage': 'This movie has already been added for fakeperson',
        'errorCode': 'MovieExistsValidator',
        'severity': 'error',
      };
      expect(FixtureSanitizer().sanitizeJson([error]), [
        {...error, 'errorMessage': 'redacted-1'},
      ]);
      for (final code in [
        'SeriesExistsValidator',
        'ArtistExistsValidator',
        'AlbumExistsValidator',
        'AuthorExistsValidator',
        'RootFolderAncestorValidator',
        'NotEmptyValidator',
      ]) {
        unchanged({'errorCode': code});
      }
      unchanged({'message': 'invalid csrf token'});
    });

    test('commands', () {
      unchanged({
        'name': 'RefreshSeries',
        'commandName': 'Refresh Series',
        'body': {'name': 'RefreshSeries', 'trigger': 'manual'},
        'status': 'completed',
        'result': 'indeterminate',
        'priority': 'normal',
        'queued': '2024-01-01T00:00:00.1234567Z',
        'duration': '00:00:01.2345678',
      });
      for (final name in [
        'MissingEpisodeSearch',
        'CutoffUnmetBookSearch',
        'RetagFiles',
      ]) {
        unchanged({'name': name});
      }
    });

    test('queue pages', () {
      unchanged({
        'page': 1,
        'sortKey': 'timeleft',
        'sortDirection': 'ascending',
        'records': [
          {
            'authorId': 3,
            'status': 'warning',
            'trackedDownloadStatus': 'warning',
            'trackedDownloadState': 'importBlocked',
            'protocol': 'usenet',
            'timeleft': '1.02:03:04',
            'quality': {
              'quality': {
                'name': 'WEBDL-1080p',
                'source': 'webdl',
                'resolution': 1080,
              },
            },
            'languages': [
              {'id': 1, 'name': 'English'},
            ],
          },
        ],
      });
      unchanged({'sortKey': 'series.sortTitle'});
      unchanged({'sortKey': 'episodes.airDateUtc'});
      for (final key in [
        'movieMetadata.inCinemas',
        'movieMetadata.digitalRelease',
        'movieMetadata.physicalRelease',
        'movies.added',
        'movies.lastSearchTime',
      ]) {
        unchanged({'sortKey': key});
      }
    });

    test('history', () {
      unchanged({
        'eventType': 'grabbed',
        'data': {
          'age': '3',
          'ageHours': '72.5083',
          'ageMinutes': '4350.5',
          'size': '1234567890',
          'protocol': '2',
          'publishedDate': '2024-01-01T00:00:00Z',
          'customFormatScore': '-10',
          'tmdbId': '12345',
          'imdbId': '0',
          'releaseSource': 'InteractiveSearch',
          'movieMatchType': 'Title',
          'releaseType': 'SingleEpisode',
          'indexerFlags': 'G_Freeleech, G_Internal',
          'reason': 'MissingFromDisk',
        },
      });
    });

    test('releases and manual import', () {
      unchanged({
        'protocol': 'torrent',
        'indexerFlags': ['G_Freeleech', 'freeleech'],
        'releaseType': 'multiSeasonPack',
        'rejections': <Object?>[],
        'quality': {
          'quality': {'name': 'Bluray-1080p Remux', 'source': 'blurayRaw'},
        },
      });
    });

    test('definitions, health and indexers', () {
      unchanged({
        'quality': {'name': 'FLAC 24bit'},
        'title': 'FLAC 24bit',
      });
      unchanged({'source': 'IndexerVIPExpiredCheck', 'type': 'notice'});
      unchanged({'source': 'RemovedMovieCheck', 'type': 'error'});
      unchanged({
        'privacy': 'semiPrivate',
        'language': 'en-US',
        'categories': [
          {'id': 5040, 'name': 'TV/HD'},
        ],
      });
    });

    test('applications and download clients', () {
      unchanged({
        'syncLevel': 'addOnly',
        'implementation': 'Sonarr',
        'implementationName': 'SABnzbd',
        'protocol': 'usenet',
        'enable': true,
        'priority': 25,
      });
    });

    test('library details', () {
      unchanged({
        'certification': 'PG-13',
        'minimumAvailability': 'preDB',
        'mediaInfo': {
          'videoCodec': 'x265',
          'videoDynamicRange': 'HDR',
          'videoDynamicRangeType': 'DV HDR10',
          'resolution': '3840x2160',
          'scanType': 'Progressive',
          'audioCodec': 'EAC3 Atmos',
          'audioLanguages': 'eng/jpn',
          'subtitles': 'eng',
        },
      });
      unchanged({
        'audioBitRate': '320 kbps',
        'audioSampleRate': '44.1kHz',
        'audioBits': '16bit',
      });
      unchanged({
        'albumType': 'Album',
        'secondaryTypes': ['Live', 'DJ-mix'],
        'artistType': 'Group',
        'isbn13': '9780000000002',
      });
      unchanged({'status': 'Returning Series'});
    });

    test('Seerr details, with the TMDB keys that hold digits', () {
      unchanged({
        'productionCountries': [
          {'iso_3166_1': 'US'},
        ],
        'spokenLanguages': [
          {'iso_639_1': 'en'},
          {'iso_639_1': ''},
        ],
        'releases': {
          'results': [
            {
              'iso_3166_1': 'GB',
              'release_dates': [
                {'iso_639_1': '', 'certification': 'PG', 'type': 3},
              ],
            },
          ],
        },
        'contentRatings': {
          'results': [
            {'iso_3166_1': 'US', 'rating': 18},
          ],
        },
      });
    });

    test('Seerr crew job keeps Director and redacts every other job', () {
      expect(
        FixtureSanitizer().sanitizeJson({
          'crew': [
            {'job': 'Director', 'name': 'a person'},
            {'job': 'Screenplay', 'name': 'another'},
            {'job': 'director'},
          ],
        }),
        {
          'crew': [
            {'job': 'Director', 'name': 'redacted-1'},
            {'job': 'redacted-2', 'name': 'redacted-3'},
            {'job': 'redacted-4'},
          ],
        },
      );
    });

    test('no other key with that many digits, and no other value there', () {
      expect(
        FixtureSanitizer().sanitizeJson({
          'iso_3166_2': 1,
          'iso_3166_1_fakeperson': 2,
          'ISO_3166_1': 3,
          'iso_3166_1': 'fakehostname',
          'iso_639_1': 'EN',
        }),
        {
          'redactedKey1': 1,
          'redactedKey2': 2,
          'redactedKey3': 3,
          'iso_3166_1': 'redacted-1',
          'iso_639_1': 'redacted-2',
        },
      );
    });

    test('Bazarr wanted and history', () {
      unchanged({
        'episode_number': '1x12',
        'year': '2001',
        'timestamp': '3 days ago',
        'parsed_timestamp': '01/02/24 10:11:12',
        'score': '98.33%',
        'action': 1,
        'matches': ['series', 'release_group'],
        'dont_matches': ['hearing_impaired'],
        'language': {'name': 'English', 'code2': 'en', 'code3': 'eng'},
      });
      for (final text in ['now', 'yesterday', 'a minute ago', 'last week']) {
        unchanged({'timestamp': text});
      }
    });
  });

  group('Bazarr system pages', () {
    void unchanged(Object? json) {
      expect(FixtureSanitizer().sanitizeJson(json), json);
    }

    test('keeps tasks, jobs, releases and log levels', () {
      unchanged({
        'data': [
          {
            'interval': 'every 3 hours',
            'job_id': 'update_release',
            'job_running': false,
            'name': 'Update Release Info',
            'next_run_in': 'in 3 hours',
            'next_run_time': 'in 3 hours',
          },
          {
            'interval': 'every Sunday at 3:00',
            'job_id': 'backup',
            'name': 'Backup Database and Configuration File',
            'next_run_in': 'day after',
            'next_run_time': 'Never',
          },
          {'interval': 'every day at 4:00', 'next_run_time': 'tomorrow'},
          {
            'interval': 'every 1 hour, 30 minutes',
            'next_run_time': 'in 5 minutes',
          },
          {'interval': 'None', 'next_run_time': 'in an hour'},
          {
            'job_id': 4,
            'job_name': 'Syncing series with Sonarr',
            'status': 'pending',
            'last_run_time': '2026-12-10T07:06:48.586571+00:00',
          },
          {'status': 'running'},
          {'job_name': 'Searching ZZ for Throwaway Movie', 'status': 'failed'},
          {'job_name': 'Searching subtitles', 'status': 'completed'},
          {'job_name': 'Manually downloading Subtitles'},
          {'name': 'v1.6.2', 'date': '2026-09-26', 'current': true},
          {
            'timestamp': '2026-12-10 07:06:37',
            'type': 'WARNING',
            'exception': null,
          },
        ],
      });
      for (final type in ['DEBUG', 'INFO', 'ERROR', 'CRITICAL']) {
        unchanged({'type': type});
      }
    });

    test('redacts what a log, a task or a job could carry', () {
      final redacted = FixtureSanitizer().sanitizeJson({
        'type': 'Login failed for fakeperson',
        'interval': 'every fakehostname',
        'next_run_time': 'at fakehostname',
        'job_id': 'fake_private_job',
        'job_name': 'Syncing fakehostname',
        'name': 'v1.6.2 fakehostname',
        'message': 'password=fakesecret at 10.0.0.1',
        'exception': 'Traceback File "/srv/fake/path.py"',
        'status': 'stuck at fakehostname',
      });
      expect(
        (redacted! as Map<String, Object?>).values,
        everyElement(startsWith('redacted-')),
      );
    });
  });

  group('refuses what it cannot parse', () {
    for (final body in [
      '<html><body>fakeperson</body></html>',
      'Set-Cookie: SID=fake',
      '{"apiKey": "FAKE-truncated',
      'fakeperson',
    ]) {
      test(jsonEncode(body), () {
        expect(() => FixtureSanitizer().sanitize(body), _refuses);
      });
    }

    test('a number too large to write back', () {
      expect(() => FixtureSanitizer().sanitize('{"a": 1e999}'), _refuses);
    });

    test('without quoting it', () {
      expect(
        () => FixtureSanitizer().sanitize('{"a": "FAKE-truncated'),
        throwsA(
          isA<UnsanitizableInput>().having(
            (e) => '$e',
            'message',
            isNot(contains('FAKE')),
          ),
        ),
      );
    });
  });

  group('command line', () {
    late Directory directory;
    late StringBuffer errors;

    setUp(() {
      directory = Directory.systemTemp.createTempSync('sanitize');
      errors = StringBuffer();
    });
    tearDown(() => directory.deleteSync(recursive: true));

    File file(String name, [String? content]) {
      final file = File('${directory.path}/$name');
      if (content != null) file.writeAsStringSync(content);
      return file;
    }

    test('writes sanitized files', () async {
      final raw = file('raw', '{"path": "/home/fakeperson"}');
      final out = file('out');
      expect(await run([raw.path, out.path], errors), 0);
      expect(jsonDecode(out.readAsStringSync()), {'path': '/redacted/1'});
    });

    test('writes nothing if any input is refused', () async {
      final good = file('good', '{}');
      final bad = file('bad', '<html>FAKE</html>');
      final out = file('out');
      expect(
        await run([good.path, out.path, bad.path, file('out2').path], errors),
        65,
      );
      expect(out.existsSync(), isFalse);
      expect('$errors', isNot(contains('FAKE')));
    });

    test('writes nothing if an output cannot be a file there', () async {
      final raw = file('raw', '{}');
      final out = file('out');
      for (final bad in [file('missing/out').path, directory.path]) {
        expect(await run([raw.path, out.path, raw.path, bad], errors), 73);
        expect(out.existsSync(), isFalse);
      }
    });

    test('rejects binary and missing inputs', () async {
      final binary = file('binary')..writeAsBytesSync([0xff, 0xfe, 0x00]);
      expect(await run([binary.path, file('out').path], errors), 66);
      expect(await run([file('none').path, file('out').path], errors), 66);
      expect(file('out').existsSync(), isFalse);
    });

    test('explains its usage', () async {
      expect(await run([], errors), 64);
      expect(await run(['only-input'], errors), 64);
    });
  });
}

final Matcher _refuses = throwsA(isA<UnsanitizableInput>());
