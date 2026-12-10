import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void _expectEvent(SubtitleHistoryEvent event, Map<String, Object?> record) {
  expect(event.whenText, contains(record['timestamp']! as String));
  expect(event.whenText, contains(record['parsed_timestamp']! as String));
  expect(tag(event.language), wireTag(record['language']));
  expect(event.provider, record['provider']);
  expect(event.score, record['score']);
  expect(event.action, record['description']);
}

void main() {
  for (final version in versions) {
    group('Bazarr $version', () {
      test('lists movie history in the server order', () async {
        final harness = Harness(version);

        final page = await succeed(
          harness.subtitles.history(SubtitleMediaType.movie),
        );

        final wire = records('movies_history', version);
        expect(page.items, hasLength(wire.length));
        for (final (index, event) in page.items.indexed) {
          final record = wire[index];
          _expectEvent(event, record);
          expect(
            event.mediaRef,
            SubtitleMedia.movie(record['radarrId']! as int),
          );
          expect(event.title, record['title']);
        }
        expect(page.page, 1);
        expect(page.hasMore, isFalse);
        final request = harness.server.requests.single;
        expect(asked(request), 'GET movies/history');
        expect(queryOf(request).keys, unorderedEquals(['start', 'length']));
        expect(queryOf(request)['start'], '0');
        expect(int.parse(queryOf(request)['length']!), greaterThan(0));
      });

      test('lists episode history in the server order', () async {
        final harness = Harness(version);

        final page = await succeed(
          harness.subtitles.history(SubtitleMediaType.episode),
        );

        final wire = records('episodes_history', version);
        expect(page.items, hasLength(wire.length));
        for (final (index, event) in page.items.indexed) {
          final record = wire[index];
          _expectEvent(event, record);
          expect(
            event.mediaRef,
            SubtitleMedia.episode(
              seriesId: record['sonarrSeriesId']! as int,
              episodeId: record['sonarrEpisodeId']! as int,
            ),
          );
          for (final part in [
            'seriesTitle',
            'episode_number',
            'episodeTitle',
          ]) {
            expect(event.title, contains(record[part]! as String));
          }
        }
        expect(asked(harness.server.requests.single), 'GET episodes/history');
      });
    });
  }

  test('shows an event without a provider or a score', () async {
    final index = records('movies_history')
        .indexWhere((record) => record['action'] == 0);

    final page = await succeed(
      Harness().subtitles.history(SubtitleMediaType.movie),
    );

    expect(page.items[index].provider, isNull);
    expect(page.items[index].score, isNull);
  });

  test('shows an event whose language is all null', () async {
    final record = records('movies_history').first
      ..['language'] = {
        'name': null,
        'code2': null,
        'code3': null,
        'forced': null,
        'hi': null,
      };
    final harness = Harness();
    harness.server.routes['GET movies/history'] = jsonAnswer({
      'data': [record],
      'total': 1,
    });

    final page = await succeed(
      harness.subtitles.history(SubtitleMediaType.movie),
    );

    expect(tag(page.items.single.language), '');
  });

  test('shows an action it does not know', () async {
    final record = records('movies_history').first
      ..['action'] = 99
      ..['description'] = 'Something new.';
    final harness = Harness();
    harness.server.routes['GET movies/history'] = jsonAnswer({
      'data': [record],
      'total': 1,
    });

    final page = await succeed(
      harness.subtitles.history(SubtitleMediaType.movie),
    );

    expect(page.items.single.action, 'Something new.');
  });

  for (final version in versions) {
    test('names the action of every recorded event ($version)', () async {
      final harness = Harness(version);

      final page = await succeed(
        harness.subtitles.history(SubtitleMediaType.movie),
      );

      final wire = records('movies_history', version);
      for (final (index, event) in page.items.indexed) {
        expect(event.kind.wire, wire[index]['action']);
        expect(event.blacklisted, wire[index]['blacklisted']);
        expect(event.upgradable, wire[index]['upgradable']);
      }
      expect(
        page.items.map((event) => event.kind).toSet(),
        containsAll([
          SubtitleAction.downloaded,
          SubtitleAction.manuallyDownloaded,
          if (version == latest) ...[
            SubtitleAction.deleted,
            SubtitleAction.synchronized,
          ],
        ]),
      );
    });
  }

  const named = {
    0: SubtitleAction.deleted,
    1: SubtitleAction.downloaded,
    2: SubtitleAction.manuallyDownloaded,
    3: SubtitleAction.upgraded,
    4: SubtitleAction.uploaded,
    5: SubtitleAction.synchronized,
    6: SubtitleAction.translated,
  };
  for (final MapEntry(key: number, value: kind) in named.entries) {
    test('reads action $number as ${kind.name}', () async {
      final record = records('movies_history').first..['action'] = number;
      final harness = Harness();
      harness.server.routes['GET movies/history'] = jsonAnswer({
        'data': [record],
        'total': 1,
      });

      final page = await succeed(
        harness.subtitles.history(SubtitleMediaType.movie),
      );

      expect(page.items.single.kind, kind);
    });
  }

  for (final odd in <Object?>[99, -1, null, '1', 1.5]) {
    test('reads action $odd as other and keeps the description', () async {
      final record = records('movies_history').first
        ..['action'] = odd
        ..['description'] = 'Something new.';
      final harness = Harness();
      harness.server.routes['GET movies/history'] = jsonAnswer({
        'data': [record],
        'total': 1,
      });

      final page = await succeed(
        harness.subtitles.history(SubtitleMediaType.movie),
      );

      expect(page.items.single.kind, SubtitleAction.other);
      expect(page.items.single.action, 'Something new.');
    });
  }

  test('reads the blacklisted and upgradable flags', () async {
    final record = records('movies_history').first
      ..['blacklisted'] = true
      ..['upgradable'] = true;
    final plain = records('movies_history').last
      ..['blacklisted'] = false
      ..['upgradable'] = null;
    final harness = Harness();
    harness.server.routes['GET movies/history'] = jsonAnswer({
      'data': [record, plain],
      'total': 2,
    });

    final page = await succeed(
      harness.subtitles.history(SubtitleMediaType.movie),
    );

    expect(page.items.first.blacklisted, isTrue);
    expect(page.items.first.upgradable, isTrue);
    expect(page.items.last.blacklisted, isFalse);
    expect(page.items.last.upgradable, isFalse);
  });

  group('history of one title', () {
    test('asks for a movie by radarrid and lists its events', () async {
      final harness = Harness();

      final events = await succeed(
        harness.subtitles.titleHistory(const SubtitleMedia.movie(2)),
      );

      final request = harness.server.requests.single;
      expect(asked(request), 'GET movies/history');
      expect(queryOf(request)['radarrid'], '2');
      expect(queryOf(request)['start'], '0');
      expect(queryOf(request)['length'], '10');
      expect(events, isNotEmpty);
      expect(
        events.every((event) => event.mediaRef == const SubtitleMedia.movie(2)),
        isTrue,
      );
    });

    test('asks for an episode by episodeid', () async {
      final harness = Harness();
      const media = SubtitleMedia.episode(seriesId: 1, episodeId: 4);

      final events = await succeed(harness.subtitles.titleHistory(media));

      final request = harness.server.requests.single;
      expect(asked(request), 'GET episodes/history');
      expect(queryOf(request)['episodeid'], '4');
      expect(queryOf(request)['start'], '0');
      expect(queryOf(request)['length'], '10');
      expect(events, isNotEmpty);
      expect(events.every((event) => event.mediaRef == media), isTrue);
    });

    test('keeps only the events of that title', () async {
      final harness = Harness();

      final events = await succeed(
        harness.subtitles.titleHistory(const SubtitleMedia.movie(1)),
      );

      final wire = records('movies_history')
          .where((record) => record['radarrId'] == 1)
          .length;
      expect(events, hasLength(wire));
    });

    test('cannot trust a server that ignored the filter', () async {
      final harness = Harness();

      expect(
        await failureOf(
          harness.subtitles.titleHistory(const SubtitleMedia.movie(99)),
        ),
        isA<MalformedResponse>(),
      );
    });

    test('has no events when the server sent none', () async {
      final harness = Harness();
      harness.server.routes['GET movies/history'] = jsonAnswer({
        'data': <Object?>[],
        'total': 0,
      });

      final events = await succeed(
        harness.subtitles.titleHistory(const SubtitleMedia.movie(1)),
      );

      expect(events, isEmpty);
    });

    test('asks nothing for a series', () async {
      final harness = Harness();

      final events = await succeed(
        harness.subtitles.titleHistory(const SubtitleMedia.series(1)),
      );

      expect(events, isEmpty);
      expect(harness.server.requests, isEmpty);
    });

    test('passes on a failure', () async {
      const failure = AuthFailed();
      final harness = Harness()..server.down = failedAnswer(failure);

      expect(
        await failureOf(
          harness.subtitles.titleHistory(const SubtitleMedia.movie(1)),
        ),
        same(failure),
      );
    });
  });

  for (final type in SubtitleMediaType.values) {
    final name = '${type.name}s';

    test('asks for the next page of ${type.name} history', () async {
      final harness = Harness();
      harness.server.routes['GET $name/history'] = jsonAnswer({
        ...fixture('${name}_history'),
        'total': 10000,
      });

      await succeed(harness.subtitles.history(type));
      final second = await succeed(harness.subtitles.history(type, page: 2));

      final [one, two] = harness.server.requests.map(queryOf).toList();
      expect(two['start'], one['length']);
      expect(two['length'], one['length']);
      expect(second.page, 2);
      expect(second.hasMore, isTrue);
    });

    test('cannot understand ${type.name} history that breaks off', () async {
      final harness = Harness()..server.down = textAnswer('{"data":[{');

      expect(
        await failureOf(harness.subtitles.history(type)),
        isA<MalformedResponse>(),
      );
    });

    test('passes on a failure for ${type.name} history', () async {
      const failure = AuthFailed();
      final harness = Harness()..server.down = failedAnswer(failure);

      expect(await failureOf(harness.subtitles.history(type)), same(failure));
    });
  }
}
