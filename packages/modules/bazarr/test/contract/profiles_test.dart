import 'dart:async';
import 'dart:convert';

import 'package:bazarr/src/api/bazarr_api.dart';
import 'package:bazarr/src/models/language_profile.dart';
import 'package:bazarr/src/screens/bazarr_source.dart';
import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _password = 'PASSWORD0123456789abcdef';
const _token = 'TOKEN0123456789abcdef';
const _apiKey = 'APIKEY0123456789abcdef';
final _secret = RegExp('$_password|$_token|$_apiKey');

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

BazarrSource _source(Harness harness, _Logger logger) => BazarrSource(
  instanceId: instanceId,
  provider: harness.subtitles,
  api: BazarrApi(harness.context.http),
  logger: logger,
  cache: harness.cache,
);

List<Object?> _recorded() => jsonDecode(recorded('profiles')) as List<Object?>;

Map<String, Object?> _profile({
  int id = 1,
  Object? name = 'Mine',
  Object? cutoff,
  Object? items,
}) => {
  'profileId': id,
  'name': name,
  'cutoff': cutoff,
  'items':
      items ??
      [
        {
          'id': 1,
          'language': 'en',
          'audio_exclude': 'False',
          'hi': 'False',
          'forced': 'False',
        },
      ],
  'mustContain': <Object?>[],
  'mustNotContain': <Object?>[],
  'originalFormat': null,
  'tag': null,
};

String _described(LanguageProfile profile) {
  String language(ProfileLanguage entry) =>
      '${tag(entry.language)}${entry.skippedWithAudio ? ':skip' : ''}';
  final cutoff = switch (profile.cutoffKind) {
    CutoffKind.none => 'none',
    CutoffKind.anyLanguage => 'any',
    CutoffKind.language => tag(profile.cutoff!),
  };
  return '${profile.id}|${profile.name}|'
      '${profile.languages.map(language).join(',')}|$cutoff';
}

Future<List<LanguageProfile>> _read(Object? body) async {
  final harness = Harness();
  harness.server.routes['GET system/languages/profiles'] = jsonAnswer(body);
  return succeed(_source(harness, _Logger()).languageProfiles());
}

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
  test('reads the recorded profiles, with their flags and cutoff', () async {
    final harness = Harness();

    final profiles = await succeed(
      _source(harness, _Logger()).languageProfiles(),
    );

    expect(profiles.map(_described), [
      '1|redacted-1|en,fr:hi,en:forced:skip|none',
      '2|redacted-2|en|en',
    ]);
    expect(harness.server.sent, ['GET system/languages/profiles']);
    expect(harness.server.requests.single.query, isEmpty);
    expect(harness.server.requests.single.method, HttpMethod.get);
  });

  test('sorts the profiles by their number', () async {
    final profiles = await _read([_profile(id: 7), _profile(id: 2)]);

    expect(profiles.map((profile) => profile.id), [2, 7]);
  });

  test('an empty list is a list of nothing', () async {
    expect(await _read(<Object?>[]), isEmpty);
  });

  test('reads the flags only as Bazarr writes them', () async {
    final profiles = await _read([
      _profile(
        items: [
          {
            'id': 1,
            'language': 'pt-BR',
            'audio_exclude': 'True',
            'hi': 'True',
            'forced': 'True',
          },
          {
            'id': 2,
            'language': 'de',
            'audio_exclude': 'yes',
            'hi': 'true',
            'forced': 1,
          },
          {'id': 3, 'language': 'fr'},
        ],
      ),
    ]);

    expect(
      _described(profiles.single),
      '1|Mine|pt-BR:forced:hi:skip,de,fr|none',
    );
  });

  test('says which language ends the search, any of them, or none', () async {
    final items = [
      for (final (id, code) in [(4, 'en'), (9, 'fr')])
        {
          'id': id,
          'language': code,
          'audio_exclude': 'False',
          'hi': 'False',
          'forced': 'False',
        },
    ];
    final profiles = await _read([
      _profile(id: 1, cutoff: 9, items: items),
      _profile(id: 2, cutoff: 65535, items: items),
      _profile(id: 3, cutoff: null, items: items),
      _profile(id: 4, cutoff: 5, items: items),
      _profile(id: 5, cutoff: 'en', items: items),
    ]);

    expect(profiles.map((profile) => _described(profile).split('|').last), [
      'fr',
      'any',
      'none',
      'none',
      'none',
    ]);
  });

  test('keeps a profile with no name and a language with no code', () async {
    final profiles = await _read([
      _profile(
        name: null,
        items: [
          {'id': 1, 'language': 'not a code with $_password'},
        ],
      ),
    ]);

    expect(profiles.single.name, '');
    expect(profiles.single.languages.single.language.code, '');
    expect(_described(profiles.single), isNot(matches(_secret)));
  });

  test('reads only the number, name, languages and cutoff', () async {
    final harness = Harness();
    final poisoned = [
      for (final record in _recorded().cast<Map<String, Object?>>())
        {
          ...record,
          'mustContain': ['word $_password'],
          'mustNotContain': [_token],
          'tag': _apiKey,
          'username': _token,
          'password': _password,
          'settings': {'token': _token},
        },
    ];
    harness.server.routes['GET system/languages/profiles'] = jsonAnswer(
      poisoned,
    );
    final logger = _Logger();

    final printed = await _printed(() async {
      final profiles = await succeed(
        _source(harness, logger).languageProfiles(),
      );
      expect(profiles.map(_described), [
        '1|redacted-1|en,fr:hi,en:forced:skip|none',
        '2|redacted-2|en|en',
      ]);
      expect(profiles.map(_described).join(), isNot(matches(_secret)));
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

  test('reads the profile of each title in the lists', () async {
    final harness = Harness();

    final movies = await succeed(harness.subtitles.browseMovies(page: 1));
    final series = await succeed(harness.subtitles.browseSeries(page: 1));
    final one = await succeed(
      harness.subtitles.forMedia(SubtitleMedia.series(1)),
    );

    expect(movies.items.map((title) => title.profileId), [1, 1, 1]);
    expect(series.items.map((title) => title.profileId), [1, 1]);
    expect(one.profileId, 1);
  });

  test('knows no profile for a title with none, or none sent', () async {
    final harness = Harness();
    harness.server.routes['GET series'] = jsonAnswer(
      fixture('series_no_profile'),
    );

    final series = await succeed(harness.subtitles.browseSeries(page: 1));

    expect(series.items.map((title) => title.profileId), [null, null]);
    expect(series.items.map((title) => title.hasProfile), [false, false]);
    final bare = await succeed(
      (Harness()
            ..server.routes['GET series'] = jsonAnswer({
              'data': [
                {'title': 'x', 'sonarrSeriesId': 4},
              ],
              'total': 1,
            }))
          .subtitles
          .browseSeries(page: 1),
    );
    expect(bare.items.single.profileId, isNull);
    expect(bare.items.single.hasProfile, isNull);
  });

  test('refuses a negative or a text profile number on a title', () async {
    final harness = Harness();
    harness.server.routes['GET movies'] = jsonAnswer({
      'data': [
        {'title': 'a', 'radarrId': 1, 'profileId': -3},
        {'title': 'b', 'radarrId': 2, 'profileId': '1'},
      ],
      'total': 2,
    });

    final movies = await succeed(harness.subtitles.browseMovies(page: 1));

    expect(movies.items.map((title) => title.profileId), [null, null]);
  });

  group('a damaged answer fails without a word of it', () {
    final broken = <String, Object?>{
      'an object': {'data': <Object?>[]},
      'a text': 'x',
      'an entry that is not an object': ['x'],
      'an entry without a number': [
        {'name': 'a', 'items': <Object?>[], 'password': _password},
      ],
      'an entry whose number is a text': [
        {'profileId': '1', 'name': 'a', 'items': <Object?>[]},
      ],
      'an entry whose number is negative': [
        {'profileId': -1, 'name': 'a', 'items': <Object?>[]},
      ],
      'an entry without languages': [
        {'profileId': 1, 'name': 'a', 'password': _password},
      ],
      'languages that are not a list': [
        {'profileId': 1, 'name': 'a', 'items': 'en'},
      ],
      'a language that is not an object': [
        {
          'profileId': 1,
          'name': 'a',
          'items': ['en'],
        },
      ],
    };
    for (final MapEntry(key: name, value: body) in broken.entries) {
      test('for $name', () async {
        final harness = Harness();
        harness.server.routes['GET system/languages/profiles'] = jsonAnswer(
          body,
        );
        final logger = _Logger();

        final failure = await failureOf(
          _source(harness, logger).languageProfiles(),
        );

        expect(failure, isA<MalformedResponse>());
        expect('$failure', isNot(matches(_secret)));
        expect(logger.lines, isEmpty);
      });
    }

    test('for a body that breaks off', () async {
      final harness = Harness();
      harness.server.routes['GET system/languages/profiles'] = textAnswer(
        '[{"profileId": 1, "name": "$_password"',
      );

      expect(
        await failureOf(_source(harness, _Logger()).languageProfiles()),
        isA<MalformedResponse>(),
      );
    });

    test('for a web page', () async {
      final harness = Harness();
      harness.server.routes['GET system/languages/profiles'] = textAnswer(
        '<html></html>',
      );

      expect(
        await failureOf(_source(harness, _Logger()).languageProfiles()),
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
      harness.server.routes['GET system/languages/profiles'] = failedAnswer(
        failure,
        status: status,
        body: _password,
      );

      final answer = await failureOf(
        _source(harness, _Logger()).languageProfiles(),
      );

      expect(answer, failure);
      expect('$answer', isNot(matches(_secret)));
    });
  }

  test('asks for nothing else of profiles, and changes nothing', () async {
    final harness = Harness();
    await succeed(_source(harness, _Logger()).languageProfiles());

    expect([
      for (final request in harness.server.requests)
        if (request.method != HttpMethod.get || request.body != null) request,
    ], isEmpty);
  });
}
