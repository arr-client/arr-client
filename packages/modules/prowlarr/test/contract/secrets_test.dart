import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prowlarr/src/models/history_records.dart';
import 'package:prowlarr/src/models/indexer_cache.dart';

import 'support.dart';

const _passkey = 'PASSKEY0123456789abcdef';
const _apiKey = 'APIKEY0123456789abcdef';
const _password = 'PASSWORD0123456789abcdef';
const _address = 'http://stub-host.invalid:8989/path-0123456789';
const _user = 'USER0123456789abcdef';
final _secret = RegExp('$_passkey|$_apiKey|$_password|stub-host|$_user');

List<Map<String, Object?>> _results() => [
  for (final (index, record) in records(fixture('search')).indexed)
    {
      ...record,
      'guid': 'https://tracker.test/dl/$index?passkey=$_passkey',
      'infoUrl': 'https://tracker.test/details/$index?passkey=$_passkey',
      'commentUrl': 'https://tracker.test/c/$index?passkey=$_passkey',
      'posterUrl': 'https://tracker.test/p/$index?passkey=$_passkey',
      'downloadUrl':
          'http://server.test/${record['indexerId']}/download'
          '?apikey=$_apiKey&link=x',
      'magnetUrl': 'magnet:?xt=urn:btih:0&tr=https%3A%2F%2Ft%2F$_passkey',
    },
];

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

String _described(ServiceFailure failure) => switch (failure) {
  Validation(:final messages) => '$failure $messages',
  _ => '$failure',
};

void _expectKept(Harness harness, List<String> printed) {
  expect(harness.logger.lines.where(_secret.hasMatch), isEmpty);
  expect(printed.where(_secret.hasMatch), isEmpty);
  expect(harness.cache.used, isEmpty);
  for (final document in harness.cache.documents.values) {
    expect(document.value, isNot(matches(_secret)));
  }
  for (final request in harness.server.requests) {
    expect('${request.path} ${request.query}', isNot(matches(_secret)));
    expect('${request.headers}', isNot(matches(_secret)));
  }
}

void main() {
  test('a search and a grab leave no trace of a key', () async {
    final harness = Harness()
      ..server.routes['GET search'] = jsonAnswer(_results())
      ..server.routes['POST search'] = jsonAnswer({
        'guid': _results().first['guid'],
        'indexerId': 1,
      });

    final printed = await _printed(() async {
      final found = await succeed(harness.indexers.search('a'));
      expect(found, hasLength(3));
      await succeed(harness.indexers.grab(found.first));
    });

    _expectKept(harness, printed);
    expect(sentBody(harness.server.requests.last), {
      'guid': _results().first['guid'],
      'indexerId': 1,
    });
  });

  group('failures say nothing of a key', () {
    final broken = <String, String>{
      'results that break off': jsonEncode(_results()).substring(0, 900),
      'a result without its indexer': jsonEncode([
        _results().first..remove('indexerId'),
      ]),
      'a result with a size that is not a number': jsonEncode([
        {..._results().first, 'size': _results().first['downloadUrl']},
        <String, Object?>{},
      ]),
    };
    for (final MapEntry(key: name, value: body) in broken.entries) {
      test('for $name', () async {
        final harness = Harness()
          ..server.routes['GET search'] = textAnswer(body);

        final printed = await _printed(() async {
          final failure = await failureOf(harness.indexers.search('a'));
          expect(_described(failure), isNot(matches(_secret)));
        });

        _expectKept(harness, printed);
      });
    }

    for (final (failure, status) in const [
      (NotFound(), 404),
      (Conflict(), 409),
      (ServerError(statusCode: 500), 500),
    ]) {
      test('for a grab refused with $status', () async {
        final harness = Harness()
          ..server.routes['GET search'] = jsonAnswer(_results())
          ..server.routes['POST search'] = failedAnswer(
            failure,
            status: status,
            body: jsonEncode({
              'message': 'failed ${_results().first['guid']}',
              'description': 'at ${_results().first['downloadUrl']}',
            }),
          );

        final printed = await _printed(() async {
          final found = await succeed(harness.indexers.search('a'));
          final refused = await failureOf(harness.indexers.grab(found.first));
          expect(_described(refused), isNot(matches(_secret)));
        });

        _expectKept(harness, printed);
      });
    }

    test('for a grab with an answer that breaks off', () async {
      final harness = Harness()
        ..server.routes['GET search'] = jsonAnswer(_results())
        ..server.routes['POST search'] = textAnswer(
          '{"guid":"${_results().first['guid']}',
        );

      final printed = await _printed(() async {
        final found = await succeed(harness.indexers.search('a'));
        expect(
          await failureOf(harness.indexers.grab(found.first)),
          isA<OutcomeUnknown>(),
        );
      });

      _expectKept(harness, printed);
    });
  });

  test('reading the indexers leaves no trace of their settings', () async {
    final wire = records(fixture('indexer'));
    for (final record in wire) {
      record['indexerUrls'] = ['https://tracker.test/$_passkey/'];
      record['fields'] = [
        {'name': 'passkey', 'value': _passkey},
      ];
    }
    final harness = Harness()..server.routes['GET indexer'] = jsonAnswer(wire);

    final printed = await _printed(() async {
      await succeed(harness.indexers.indexers());
      await succeed(harness.indexers.categories());
    });

    _expectKept(harness, printed);
  });

  test(
    'the app, the search kind and the time keep no address or key',
    () async {
      final wire = <String, Object?>{
        ...(fixture('history')! as Map<String, Object?>),
        'records': [
          for (final record in records((fixture('history')! as Map)['records']))
            {
              ...record,
              'data': {
                ...(record['data']! as Map<String, Object?>),
                'source': 'Sonarr/4.0 $_user',
                'queryType': 'tv-search',
                'elapsedTime': '2500',
                'url': '$_address?apikey=$_apiKey',
                'host': 'stub-host.invalid',
                'categories': _passkey,
              },
            },
        ],
      };
      final harness = Harness()
        ..server.routes['GET history'] = jsonAnswer(wire);
      final stats = fixture('indexerstats')! as Map<String, Object?>;
      harness.server.routes['GET indexerstats'] = jsonAnswer({
        ...stats,
        'userAgents': [
          {
            'userAgent': 'Radarr/5 $_user',
            'numberOfQueries': 3,
            'numberOfGrabs': 1,
          },
        ],
        'hosts': [
          {
            'host': 'stub-host.invalid',
            'numberOfQueries': 3,
            'numberOfGrabs': 1,
          },
        ],
      });

      final printed = await _printed(() async {
        final page = await succeed(
          harness.history.page(const IndexerHistoryFilter()),
        );
        final report = await succeed(
          (harness.indexers as IndexerStatistics).indexerReport(
            from: DateTime.utc(2026, 11),
            to: DateTime.utc(2026, 12),
          ),
        );
        final shown = [
          for (final event in page.items)
            [
              event.app,
              event.queryType,
              event.elapsedMs,
              event.query,
              event.title,
              event.client,
              event.indexerId,
              event.rawKind,
            ],
          for (final app in report.apps) [app.app, app.queries, app.grabs],
        ].join(' ');
        expect(page.items.first.app, 'Sonarr');
        expect(shown, isNot(matches(_secret)));
        expect(shown, isNot(contains('stub-host')));
      });

      _expectKept(harness, printed);
    },
  );

  group('an agent, a source or a kind that is not a plain name', () {
    final attacks = <String>[
      'Sonarr (apikey=abcdef)',
      'passkey=0123456789abcdef0123456789abcdef',
      'apikey=0123456789abcdef0123456789abcdef0123',
      'me@example.com',
      '192.168.1.5',
      'user:pass@host/x',
      '\u202eSonarr\u202c',
      'Sonarr\u200f',
      '0123456789abcdef0123456789abcdef0123456789abcdef',
      'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.dozjgNryP4J3jVmNHl0w5N',
      '/home/user/.config/Prowlarr/config.xml',
      r'C:\Users\someone\AppData\key.txt',
      '\u0405\u043e\u043d\u0430rr\u0430',
      'tv-search apikey=abc',
      'example.com',
      'nas.example.com',
      'nas-01.local',
      'a.b.c.d.e',
      'example.com/path',
      'michael',
      'john.smith',
      'Michael Dodd',
      'Michael-Dodds-MacBook-Pro',
      'mikes-iphone',
      'my-nas',
      'jsmith1980',
      'ab12cd',
      'abc123def456',
      'deadbeef',
      'abcdefghijklmno',
      'Sonarrr',
      'x' * 80,
    ];

    for (final attack in attacks) {
      test('is shown as no app: ${attacks.indexOf(attack)}', () async {
        final wire = <String, Object?>{
          'page': 1,
          'pageSize': 50,
          'totalRecords': 1,
          'records': [
            {
              'id': 1,
              'indexerId': 1,
              'date': '2026-12-09T11:00:37Z',
              'successful': true,
              'eventType': 'indexerQuery',
              'data': {
                'source': attack,
                'queryType': attack,
                'elapsedTime': '5',
              },
            },
          ],
        };
        final harness = Harness()
          ..server.routes['GET history'] = jsonAnswer(wire)
          ..server.routes['GET indexerstats'] = jsonAnswer({
            'indexers': <Object?>[],
            'userAgents': [
              {'userAgent': attack, 'numberOfQueries': 2, 'numberOfGrabs': 1},
            ],
          });

        final printed = await _printed(() async {
          final event = (await succeed(
            harness.history.page(const IndexerHistoryFilter()),
          )).items.single;
          final report = await succeed(
            (harness.indexers as IndexerStatistics).indexerReport(
              from: DateTime.utc(2026, 11),
              to: DateTime.utc(2026, 12),
            ),
          );
          expect(event.app, isNull);
          expect(event.queryType, isNull);
          expect(report.apps.single.app, isNull);
          expect(report.apps.single.queries, 2);
        });

        _expectKept(harness, printed);
      });
    }
  });

  test('a known app is named from the list, whatever the sent case', () async {
    final harness = Harness()
      ..server.routes['GET indexerstats'] = jsonAnswer({
        'indexers': <Object?>[],
        'userAgents': [
          for (final agent in ['Sonarr/4.0.9 (x)', 'radarr', 'Mozilla/5.0'])
            {'userAgent': agent, 'numberOfQueries': 1, 'numberOfGrabs': 0},
        ],
      });

    final report = await succeed(
      (harness.indexers as IndexerStatistics).indexerReport(
        from: DateTime.utc(2026, 11),
        to: DateTime.utc(2026, 12),
      ),
    );

    expect(
      [for (final app in report.apps) app.app],
      ['Sonarr', 'Radarr', 'Mozilla'],
    );
  });

  test('the kept copy of the indexers carries no setting', () async {
    final wire = records(fixture('indexer'));
    for (final record in wire) {
      record['indexerUrls'] = ['https://tracker.test/$_passkey/'];
      record['legacyUrls'] = ['https://old.test/$_apiKey/'];
      record['description'] = _password;
      record['infoLink'] = _address;
      record['fields'] = [
        {'name': 'passkey', 'value': _passkey},
      ];
    }
    final harness = Harness()..server.routes['GET indexer'] = jsonAnswer(wire);

    final kept = encodeIndexers(await succeed(harness.indexers.indexers()));

    expect(kept, isNot(matches(_secret)));
    expect(kept, isNot(contains('tracker.test')));
    expect(decodeIndexers(kept), hasLength(2));
  });

  group('the setup of Prowlarr leaves no trace of a key, a password or an address', () {
    Map<String, Object?> seeded(Map<String, Object?> record) {
      final kept = {
        'id',
        'name',
        'label',
        'enable',
        'protocol',
        'priority',
        'syncLevel',
        'implementation',
        'implementationName',
        'tags',
        'applicationIds',
        'indexerIds',
        'indexerProxyIds',
        'notificationIds',
      };
      return {
        for (final MapEntry(:key, :value) in record.entries)
          key: kept.contains(key) ? value : _tainted(value),
        'fields': [
          {'name': 'apiKey', 'value': _apiKey, 'privacy': 'apiKey'},
          {'name': 'password', 'value': _password, 'privacy': 'password'},
          {'name': 'username', 'value': _user, 'privacy': 'userName'},
          {'name': 'baseUrl', 'value': _address, 'privacy': 'normal'},
          {'name': 'host', 'value': 'stub-host.invalid', 'privacy': 'normal'},
        ],
        'apiKey': _apiKey,
        'password': _password,
        'username': _user,
        'baseUrl': _address,
        'prowlarrUrl': _address,
        'host': 'stub-host.invalid',
        'infoLink': '$_address?apikey=$_apiKey',
        'configContract': _password,
      };
    }

    Harness server() => Harness()
      ..server.routes['GET applications'] = jsonAnswer([
        for (final record in records(fixture('applications'))) seeded(record),
      ])
      ..server.routes['GET downloadclient'] = jsonAnswer([
        for (final record in records(fixture('downloadclient'))) seeded(record),
      ])
      ..server.routes['GET tag/detail'] = jsonAnswer([
        for (final record in records(fixture('tag_detail'))) seeded(record),
      ])
      ..server.routes['GET health'] = jsonAnswer([
        for (final record in records(fixture('health')))
          {
            ...record,
            'message': 'Failed at $_address with $_apiKey and $_password',
            'wikiUrl': '$_address?apikey=$_apiKey',
          },
        {
          'source': 'ApplicationStatusCheck',
          'type': 'warning',
          'message': 'Applications unavailable due to failures: Alpha',
          'details': '$_address $_apiKey',
          'wikiUrl': _address,
        },
      ]);

    test('in the models', () async {
      final harness = server();

      final printed = await _printed(() async {
        final applications = await succeed(harness.setup.applications());
        final clients = await succeed(harness.setup.downloadClients());
        final tags = await succeed(harness.setup.tags());
        final problems = await succeed(harness.setup.applicationProblems());

        expect(applications, isNotEmpty);
        expect(clients, isNotEmpty);
        expect(tags, isNotEmpty);
        expect(problems, hasLength(1));
        final shown = [
          for (final a in applications)
            [a.id, a.name, a.kind, a.syncLevel, a.enabled, a.tagIds],
          for (final c in clients)
            [c.id, c.name, c.protocol, c.enabled, c.priority],
          for (final t in tags)
            [t.id, t.label, t.applicationIds, t.indexerIds, t.otherUses],
          for (final p in problems) [p.message, p.isError],
        ].join(' ');
        expect(shown, isNot(matches(_secret)));
      });

      _expectKept(harness, printed);
      expect(
        harness.server.sent,
        unorderedEquals([
          'GET applications',
          'GET downloadclient',
          'GET tag/detail',
          'GET health',
        ]),
      );
    });

    group('in a failure', () {
      for (final (route, read)
          in <(String, Future<ServiceFailure> Function(Harness))>[
            ('GET applications', (h) => failureOf(h.setup.applications())),
            ('GET downloadclient', (h) => failureOf(h.setup.downloadClients())),
            ('GET tag/detail', (h) => failureOf(h.setup.tags())),
            ('GET health', (h) => failureOf(h.setup.applicationProblems())),
          ]) {
        test('of $route', () async {
          final harness = Harness()
            ..server.routes[route] = textAnswer(
              '[{"id": 1, "apiKey": "$_apiKey", "fields": [{"value": "$_password"',
            );

          final printed = await _printed(() async {
            expect(_described(await read(harness)), isNot(matches(_secret)));
          });

          _expectKept(harness, printed);
        });

        test('of $route refused with a body that repeats them', () async {
          final harness = Harness()
            ..server.routes[route] = failedAnswer(
              const ServerError(statusCode: 500),
              status: 500,
              body: jsonEncode({'message': '$_address $_apiKey $_password'}),
            );

          final printed = await _printed(() async {
            expect(_described(await read(harness)), isNot(matches(_secret)));
          });

          _expectKept(harness, printed);
        });
      }
    });
  });
}

Object? _tainted(Object? value) => switch (value) {
  String() => '$_address?apikey=$_apiKey&p=$_password',
  List<Object?>() => [for (final item in value) _tainted(item)],
  Map<String, Object?>() => {
    for (final MapEntry(:key, :value) in value.entries) key: _tainted(value),
  },
  _ => value,
};
