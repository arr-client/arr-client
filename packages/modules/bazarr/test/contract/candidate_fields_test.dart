import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _movie = SubtitleMedia.movie(2);
const _episode = SubtitleMedia.episode(seriesId: 1, episodeId: 3);

Future<List<SubtitleCandidate>> _found(
  Map<String, Object?> record, {
  String version = latest,
}) async {
  final harness = Harness(version);
  harness.server.routes['GET providers/movies'] = jsonAnswer({
    'data': [record],
  });
  return succeed(harness.subtitles.manualSearch(_movie));
}

void main() {
  for (final version in versions) {
    for (final (media, name) in const [
      (_movie, 'providers_movies'),
      (_episode, 'providers_episodes'),
    ]) {
      test('reads the release and the uploader of $name of $version', () async {
        final harness = Harness(version);

        final found = await succeed(harness.subtitles.manualSearch(media));

        final wire = records(name, version);
        expect(found, hasLength(wire.length));
        for (final (index, candidate) in found.indexed) {
          final record = wire[index];
          expect(candidate.releases, record['release_info']);
          expect(candidate.releases, isNotEmpty);
          expect(candidate.uploader, record['uploader']);
          expect(candidate.score, record['score']);
          expect(candidate.score, inInclusiveRange(0, 100));
        }
      });
    }

    test('reads the video path of a movie of $version', () async {
      final harness = Harness(version);
      harness.server.routes['GET movies'] = jsonAnswer(
        fixture('movie_3', version),
      );

      final title = await succeed(
        harness.subtitles.forMedia(const SubtitleMedia.movie(3)),
      );

      expect(title.videoPath, records('movie_3', version).single['path']);
      expect(title.videoPath, isNotNull);
    });

    test('reads the video path of an episode of $version', () async {
      final harness = Harness(version);
      harness.server.routes['GET episodes'] = jsonAnswer(
        fixture('episode_2', version),
      );

      final title = await succeed(
        harness.subtitles.forMedia(
          const SubtitleMedia.episode(seriesId: 1, episodeId: 2),
        ),
      );

      expect(title.videoPath, records('episode_2', version).single['path']);
      expect(title.videoPath, isNotNull);
    });
  }

  test('reads an uploader when one is sent', () async {
    final record = records('providers_movies').first;

    final found = await _found({...record, 'uploader': 'someone'});

    expect(found.single.uploader, 'someone');
  });

  for (final (name, change) in <(String, void Function(Map<String, Object?>))>[
    ('a null uploader', (record) => record['uploader'] = null),
    ('a missing uploader', (record) => record.remove('uploader')),
    ('an empty uploader', (record) => record['uploader'] = ''),
    ('a uploader that is not text', (record) => record['uploader'] = 4),
  ]) {
    test('has no uploader for $name', () async {
      final record = {...records('providers_movies').first};
      change(record);

      expect((await _found(record)).single.uploader, isNull);
    });
  }

  for (final (name, change) in <(String, void Function(Map<String, Object?>))>[
    ('an empty list', (record) => record['release_info'] = <Object?>[]),
    ('null', (record) => record['release_info'] = null),
    ('missing', (record) => record.remove('release_info')),
    ('not a list', (record) => record['release_info'] = 'text'),
  ]) {
    test('has no release for $name and still lists the candidate', () async {
      final record = {...records('providers_movies').first};
      change(record);

      final found = await _found(record);

      expect(found.single.releases, isEmpty);
      expect(found.single.token, record['subtitle']);
    });
  }

  test('keeps the first release first and drops entries that are not text', () {
    final record = {
      ...records('providers_movies').first,
      'release_info': ['A.x264-GROUP', 3, null, 'B.x265-OTHER'],
    };

    return _found(record).then((found) {
      expect(found.single.releases, ['A.x264-GROUP', 'B.x265-OTHER']);
    });
  });

  test('has no video path when the record sends none', () async {
    final record = {...records('movie_3').single}..remove('path');
    final harness = Harness();
    harness.server.routes['GET movies'] = jsonAnswer({
      'data': [record],
    });

    final title = await succeed(
      harness.subtitles.forMedia(const SubtitleMedia.movie(3)),
    );

    expect(title.videoPath, isNull);
  });

  test('keeps the score outside the scale as the server sent it', () async {
    final record = {...records('providers_movies').first, 'score': 180};

    expect((await _found(record)).single.score, 180);
  });
}
