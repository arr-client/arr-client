import 'dart:async';

import 'package:bazarr/src/api/bazarr_api.dart';
import 'package:bazarr/src/models/provider_status.dart';
import 'package:bazarr/src/screens/bazarr_source.dart';
import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _password = 'PASSWORD0123456789abcdef';
const _token = 'TOKEN0123456789abcdef';
const _user = 'USER0123456789abcdef';
const _apiKey = 'APIKEY0123456789abcdef';
final _secret = RegExp('$_password|$_token|$_user|$_apiKey');

class _Logger implements Logger {
  final lines = <String>[];

  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) => lines.add('$message $error');
}

BazarrSource _source(Harness harness, _Logger logger) {
  final api = BazarrApi(harness.context.http);
  return BazarrSource(
    instanceId: instanceId,
    provider: harness.subtitles,
    api: api,
    logger: logger,
    cache: harness.cache,
  );
}

Map<String, Object?> _poisoned(Map<String, Object?> record) => {
  ...record,
  'username': _user,
  'password': _password,
  'token': _token,
  'apikey': _apiKey,
  'settings': {'password': _password, 'token': _token},
  'url': 'https://$_user:$_password@provider.test/?apikey=$_apiKey',
};

List<String> _described(List<ProviderStatus> statuses) => [
  for (final status in statuses)
    '${status.name}|${status.health.name}|${status.reason}|${status.retry}',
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

void main() {
  test('reads the recorded providers, the throttled one first', () async {
    final harness = Harness();
    harness.server.routes['GET providers'] = jsonAnswer(fixture('providers'));

    final statuses = await succeed(
      _source(harness, _Logger()).providerStatuses(),
    );

    expect(_described(statuses), [
      'subf2m|throttled|ConfigurationError|in 12 hours',
      'tvsubtitles|good|null|null',
      'yifysubtitles|good|null|null',
    ]);
    expect(harness.server.sent, ['GET providers']);
    expect(harness.server.requests.single.query, isEmpty);
  });

  test('sorts throttled, failing, unknown, then good, by name', () async {
    final harness = Harness();
    harness.server.routes['GET providers'] = jsonAnswer({
      'data': [
        {'name': 'zeta', 'status': 'Good', 'retry': '-'},
        {'name': 'Beta', 'status': 'ServiceUnavailable', 'retry': '-'},
        {'name': 'omega', 'status': null, 'retry': null},
        {'name': 'alpha', 'status': 'Good', 'retry': '-'},
        {'name': 'gamma', 'status': 'TooManyRequests', 'retry': 'in 3 hours'},
        {'name': 'delta', 'status': 'TooManyRequests', 'retry': 'in 1 hour'},
      ],
    });

    final statuses = await succeed(
      _source(harness, _Logger()).providerStatuses(),
    );

    expect(_described(statuses), [
      'delta|throttled|TooManyRequests|in 1 hour',
      'gamma|throttled|TooManyRequests|in 3 hours',
      'Beta|failing|ServiceUnavailable|null',
      'omega|unknown|null|null',
      'alpha|good|null|null',
      'zeta|good|null|null',
    ]);
  });

  test('an empty list is a list of nothing', () async {
    final harness = Harness();
    harness.server.routes['GET providers'] = jsonAnswer({'data': <Object?>[]});

    expect(
      await succeed(_source(harness, _Logger()).providerStatuses()),
      isEmpty,
    );
  });

  group('counts', () {
    SubtitleOverview overview(Harness harness) =>
        harness.subtitles as SubtitleOverview;

    for (final (version, active, throttled, failing) in [
      ('1.6.2', 2, 1, 0),
      ('1.5.0', 1, 1, 0),
    ]) {
      test('the recorded $version providers are counted', () async {
        final harness = Harness();
        harness.server.routes['GET providers'] = jsonAnswer(
          fixture('providers', version),
        );

        final counts = await succeed(overview(harness).providerCounts());

        expect(counts.active, active);
        expect(counts.throttled, throttled);
        expect(counts.failing, failing);
        expect(counts.unknown, 0);
        expect(counts.total, active + throttled + failing);
        expect(counts.hasTrouble, isTrue);
        expect(harness.server.sent, ['GET providers']);
      });
    }

    test(
      'an edited copy of a recorded fixture with no wait counts as failing',
      () async {
        final harness = Harness();
        final edited = records('providers');
        edited.first['retry'] = '-';
        harness.server.routes['GET providers'] = jsonAnswer({'data': edited});

        final counts = await succeed(overview(harness).providerCounts());

        expect((counts.active, counts.throttled, counts.failing), (2, 0, 1));
      },
    );

    test(
      'an edited copy of a recorded fixture with only good ones has no trouble',
      () async {
        final harness = Harness();
        final edited = records('providers');
        edited.first['status'] = 'Good';
        edited.first['retry'] = '-';
        harness.server.routes['GET providers'] = jsonAnswer({'data': edited});

        final counts = await succeed(overview(harness).providerCounts());

        expect((counts.active, counts.total, counts.hasTrouble), (3, 3, false));
      },
    );

    test(
      'an edited copy of a recorded fixture with a missing status is unknown',
      () async {
        final harness = Harness();
        final edited = records('providers');
        edited.first['status'] = null;
        harness.server.routes['GET providers'] = jsonAnswer({'data': edited});

        final counts = await succeed(overview(harness).providerCounts());

        expect((counts.active, counts.unknown, counts.total), (2, 1, 3));
      },
    );

    test('an empty list counts nothing', () async {
      final harness = Harness();
      harness.server.routes['GET providers'] = jsonAnswer({
        'data': <Object?>[],
      });

      final counts = await succeed(overview(harness).providerCounts());

      expect(counts.total, 0);
    });

    test('says a failed read as the failure it is', () async {
      final harness = Harness();
      harness.server.routes['GET providers'] = failedAnswer(
        const ServerError(statusCode: 500),
        status: 500,
      );

      expect(
        await failureOf(overview(harness).providerCounts()),
        const ServerError(statusCode: 500),
      );
    });
  });

  test('reads only the name, the status and the retry', () async {
    final harness = Harness();
    final records = (fixture('providers')['data']! as List<Object?>)
        .cast<Map<String, Object?>>();
    harness.server.routes['GET providers'] = jsonAnswer({
      'data': records.map(_poisoned).toList(),
      'password': _password,
    });
    final logger = _Logger();

    final printed = await _printed(() async {
      final statuses = await succeed(
        _source(harness, logger).providerStatuses(),
      );
      expect(_described(statuses), [
        'subf2m|throttled|ConfigurationError|in 12 hours',
        'tvsubtitles|good|null|null',
        'yifysubtitles|good|null|null',
      ]);
      expect(_described(statuses).join(), isNot(matches(_secret)));
    });

    expect(logger.lines.where(_secret.hasMatch), isEmpty);
    expect(printed.where(_secret.hasMatch), isEmpty);
    for (final request in harness.server.requests) {
      expect(
        '${request.path} ${request.query} ${request.headers}',
        isNot(matches(_secret)),
      );
    }
  });

  test(
    'drops a status or a retry that carries anything but a reason',
    () async {
      final harness = Harness();
      harness.server.routes['GET providers'] = jsonAnswer({
        'data': [
          {
            'name': 'a',
            'status': 'Login failed for $_user with $_password',
            'retry': 'in 2 hours for $_token',
          },
          {'name': 'b', 'status': 'Error: $_apiKey', 'retry': '-'},
        ],
      });
      final logger = _Logger();

      final statuses = await succeed(
        _source(harness, logger).providerStatuses(),
      );

      expect(_described(statuses), [
        'a|throttled|null|null',
        'b|failing|null|null',
      ]);
      expect(logger.lines, isEmpty);
    },
  );

  group('a damaged answer fails without a word of it', () {
    final broken = <String, Object?>{
      'not an object': <Object?>[],
      'data that is not a list': {'data': 'x'},
      'an entry that is not an object': {
        'data': ['x'],
      },
      'an entry without a name': {
        'data': [
          {'status': 'Good', 'retry': '-', 'password': _password},
        ],
      },
      'an entry whose name is a number': {
        'data': [
          {'name': 7, 'status': 'Good', 'password': _password},
        ],
      },
    };
    for (final MapEntry(key: name, value: body) in broken.entries) {
      test('for $name', () async {
        final harness = Harness();
        harness.server.routes['GET providers'] = jsonAnswer(body);
        final logger = _Logger();

        final failure = await failureOf(
          _source(harness, logger).providerStatuses(),
        );

        expect(failure, isA<MalformedResponse>());
        expect('$failure', isNot(matches(_secret)));
        expect(logger.lines, isEmpty);
      });
    }

    test('for a body that breaks off', () async {
      final harness = Harness();
      harness.server.routes['GET providers'] = textAnswer(
        '{"data": [{"name": "a", "password": "$_password"',
      );

      expect(
        await failureOf(_source(harness, _Logger()).providerStatuses()),
        isA<MalformedResponse>(),
      );
    });

    test('for a web page', () async {
      final harness = Harness();
      harness.server.routes['GET providers'] = textAnswer('<html></html>');

      expect(
        await failureOf(_source(harness, _Logger()).providerStatuses()),
        isA<ProxyInterception>(),
      );
    });
  });

  for (final (failure, status) in const [
    (AuthFailed(), 401),
    (NotFound(), 404),
    (ServerError(statusCode: 500), 500),
  ]) {
    test('says $status as the failure it is', () async {
      final harness = Harness();
      harness.server.routes['GET providers'] = failedAnswer(
        failure,
        status: status,
        body: _password,
      );

      final answer = await failureOf(
        _source(harness, _Logger()).providerStatuses(),
      );

      expect(answer, failure);
      expect('$answer', isNot(matches(_secret)));
    });
  }
}
