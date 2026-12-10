import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _secret = 'SECRETsubsid0123456789';

String _described(SubtitleBlacklistEntry entry) =>
    '${entry.title}|${entry.mediaRef.kind.name}|${tag(entry.language)}|'
    '${entry.provider}|${entry.whenText}';

Map<String, Object?> _poisoned(Map<String, Object?> record) => {
  ...record,
  'subs_id': _secret,
  'subtitles_path': '/media/$_secret.srt',
  'path': '/media/$_secret.mkv',
  'password': _secret,
};

void main() {
  test('lists movie entries in the server order, in one read', () async {
    final harness = Harness();

    final page = await succeed(
      harness.subtitles.blacklist(SubtitleMediaType.movie),
    );

    final wire = records('movies_blacklist');
    expect(page.items, hasLength(wire.length));
    for (final (index, entry) in page.items.indexed) {
      final record = wire[index];
      expect(entry.title, record['title']);
      expect(entry.mediaRef, SubtitleMedia.movie(record['radarrId']! as int));
      expect(tag(entry.language), wireTag(record['language']));
      expect(entry.provider, record['provider']);
      expect(entry.whenText, contains(record['timestamp']! as String));
      expect(entry.whenText, contains(record['parsed_timestamp']! as String));
    }
    expect(page.hasMore, isFalse);
    final request = harness.server.requests.single;
    expect(asked(request), 'GET movies/blacklist');
    expect(request.query, isEmpty);
  });

  test('lists episode entries in the server order, paged', () async {
    final harness = Harness();

    final page = await succeed(
      harness.subtitles.blacklist(SubtitleMediaType.episode),
    );

    final wire = records('episodes_blacklist');
    expect(page.items, hasLength(wire.length));
    for (final (index, entry) in page.items.indexed) {
      final record = wire[index];
      expect(
        entry.mediaRef,
        SubtitleMedia.series(record['sonarrSeriesId']! as int),
      );
      for (final part in ['seriesTitle', 'episode_number', 'episodeTitle']) {
        expect(entry.title, contains(record[part]! as String));
      }
      expect(tag(entry.language), wireTag(record['language']));
      expect(entry.provider, record['provider']);
    }
    expect(page.page, 1);
    expect(page.hasMore, isFalse);
    final request = harness.server.requests.single;
    expect(asked(request), 'GET episodes/blacklist');
    expect(queryOf(request).keys, unorderedEquals(['start', 'length']));
    expect(queryOf(request)['start'], '0');
    expect(int.parse(queryOf(request)['length']!), greaterThan(0));
  });

  test('never asks the movie blacklist for a page', () async {
    final harness = Harness();

    await succeed(
      harness.subtitles.blacklist(SubtitleMediaType.movie, page: 3),
    );

    expect(harness.server.requests.single.query, isEmpty);
  });

  test('says there is more when the page of episodes is full', () async {
    final record = records('episodes_blacklist').first;
    final harness = Harness();
    harness.server.routes['GET episodes/blacklist'] = jsonAnswer({
      'data': List.filled(50, record),
    });

    final first = await succeed(
      harness.subtitles.blacklist(SubtitleMediaType.episode),
    );
    final second = await succeed(
      harness.subtitles.blacklist(SubtitleMediaType.episode, page: 2),
    );

    expect(first.hasMore, isTrue);
    expect(second.page, 2);
    final [one, two] = harness.server.requests.map(queryOf).toList();
    expect(one['start'], '0');
    expect(two['start'], one['length']);
  });

  test('says there is no more when the page of episodes is short', () async {
    final record = records('episodes_blacklist').first;
    final harness = Harness();
    harness.server.routes['GET episodes/blacklist'] = jsonAnswer({
      'data': List.filled(49, record),
    });

    final page = await succeed(
      harness.subtitles.blacklist(SubtitleMediaType.episode),
    );

    expect(page.hasMore, isFalse);
  });

  test('shows an empty blacklist', () async {
    final harness = Harness();
    harness.server.routes['GET movies/blacklist'] = jsonAnswer({
      'data': <Object?>[],
    });

    final page = await succeed(
      harness.subtitles.blacklist(SubtitleMediaType.movie),
    );

    expect(page.items, isEmpty);
    expect(page.hasMore, isFalse);
  });

  test('shows an entry with no provider and a language of all null', () async {
    final record = {
      ...records('movies_blacklist').first,
      'provider': null,
      'language': {
        'name': null,
        'code2': null,
        'code3': null,
        'forced': null,
        'hi': null,
      },
    };
    final harness = Harness();
    harness.server.routes['GET movies/blacklist'] = jsonAnswer({
      'data': [record],
    });

    final entry = (await succeed(
      harness.subtitles.blacklist(SubtitleMediaType.movie),
    )).items.single;

    expect(entry.provider, isNull);
    expect(tag(entry.language), '');
  });

  for (final type in SubtitleMediaType.values) {
    final name = '${type.name}s';
    final titleField = type == SubtitleMediaType.movie
        ? 'title'
        : 'seriesTitle';
    final idField = type == SubtitleMediaType.movie
        ? 'radarrId'
        : 'sonarrSeriesId';

    test(
      'reads only the title, language, provider and time of $name',
      () async {
        final harness = Harness();
        harness.server.routes['GET $name/blacklist'] = jsonAnswer({
          'data': records('${name}_blacklist').map(_poisoned).toList(),
          'password': _secret,
        });

        final page = await succeed(harness.subtitles.blacklist(type));

        final text = page.items.map(_described).join();
        expect(text, isNotEmpty);
        expect(text, isNot(contains(_secret)));
        expect(text, isNot(contains('/media/')));
        for (final request in harness.server.requests) {
          expect(
            '${request.path} ${request.query} ${request.headers}',
            isNot(contains(_secret)),
          );
        }
      },
    );

    test('refuses an entry without its title for $name', () async {
      final record = {...records('${name}_blacklist').first}
        ..remove(titleField);
      final harness = Harness();
      harness.server.routes['GET $name/blacklist'] = jsonAnswer({
        'data': [record],
      });

      final failure = await failureOf(harness.subtitles.blacklist(type));

      expect(failure, isA<MalformedResponse>());
    });

    test('refuses an entry without its id for $name', () async {
      final record = {...records('${name}_blacklist').first}..remove(idField);
      final harness = Harness();
      harness.server.routes['GET $name/blacklist'] = jsonAnswer({
        'data': [record],
      });

      expect(
        await failureOf(harness.subtitles.blacklist(type)),
        isA<MalformedResponse>(),
      );
    });

    for (final (label, body) in <(String, Object?)>[
      ('a list instead of an object', <Object?>[]),
      ('data that is not a list', {'data': 'x'}),
      (
        'an entry that is not an object',
        {
          'data': ['x'],
        },
      ),
    ]) {
      test('fails on $label for $name', () async {
        final harness = Harness();
        harness.server.routes['GET $name/blacklist'] = jsonAnswer(body);

        expect(
          await failureOf(harness.subtitles.blacklist(type)),
          isA<MalformedResponse>(),
        );
      });
    }

    test('cannot understand $name that break off', () async {
      final harness = Harness();
      harness.server.routes['GET $name/blacklist'] = textAnswer(
        '{"data":[{"subs_id":"$_secret"',
      );

      final failure = await failureOf(harness.subtitles.blacklist(type));

      expect(failure, isA<MalformedResponse>());
      expect('$failure', isNot(contains(_secret)));
    });

    test('says a web page for $name is a proxy', () async {
      final harness = Harness();
      harness.server.routes['GET $name/blacklist'] = textAnswer(
        '<html></html>',
      );

      expect(
        await failureOf(harness.subtitles.blacklist(type)),
        isA<ProxyInterception>(),
      );
    });

    test('passes on a failure for $name', () async {
      const failure = AuthFailed();
      final harness = Harness()..server.down = failedAnswer(failure);

      expect(await failureOf(harness.subtitles.blacklist(type)), same(failure));
    });

    test('sends nothing but a read for $name', () async {
      final harness = Harness();

      await succeed(harness.subtitles.blacklist(type));

      expect(harness.server.requests.map((r) => r.method), [HttpMethod.get]);
    });
  }
}
