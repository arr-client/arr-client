import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _movie = SubtitleMedia.movie(2);
const _episode = SubtitleMedia.episode(seriesId: 1, episodeId: 3);
const _language = SubtitleLanguage(code: 'es');
const _candidate = SubtitleCandidate(
  provider: 'someprovider',
  language: _language,
  score: 90,
  originalFormat: 'False',
  token: 'token',
);
const _file = SubtitleFile(
  mediaType: SubtitleMediaType.movie,
  mediaId: 2,
  path: '/media/film.es.srt',
  language: _language,
);

ServiceResult<void> _search(Harness harness) =>
    harness.subtitles.autoSearch(_episode, _language);

ServiceResult<void> _download(Harness harness) =>
    harness.subtitles.download(_movie, _candidate);

ServiceResult<void> _sync(Harness harness) => harness.subtitles.sync(_file);

ServiceResult<void> _upload(Harness harness) => harness.subtitles.upload(
  _movie,
  SubtitleUpload(
    filename: 'film.es.srt',
    bytes: Uint8List.fromList([49, 10]),
    language: _language,
  ),
);

void main() {
  for (final (name, write) in <(String, ServiceResult<void> Function(Harness))>[
    ('automatic search', _search),
    ('download', _download),
    ('synchronization', _sync),
    ('upload', _upload),
  ]) {
    group(name, () {
      test('is given at least the time of the manual search', () async {
        final harness = Harness();

        await accepted(write(harness));

        expect(
          harness.server.requests.single.timeout,
          greaterThanOrEqualTo(const Duration(minutes: 2)),
        );
      });

      test('answering after 45 seconds is accepted', () async {
        final harness = Harness();
        harness.server.answersAfter = const Duration(seconds: 45);

        await accepted(write(harness));

        expect(harness.server.requests, hasLength(1));
      });

      test('never answering is an unknown outcome, sent once', () async {
        final harness = Harness();
        harness.server.answersAfter = const Duration(days: 1);

        expect(await failureOf(write(harness)), isA<OutcomeUnknown>());
        expect(harness.server.requests, hasLength(1));
      });
    });
  }

  test('a delete keeps the limit of the client', () async {
    final harness = Harness();

    await accepted(harness.subtitles.delete(_file));

    expect(harness.server.requests.single.timeout, isNull);
  });
}
