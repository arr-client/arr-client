import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

SubtitleOverview _overview(Harness harness) =>
    harness.subtitles as SubtitleOverview;

Map<String, Object?> _wanted({
  required String title,
  required int series,
  required int episode,
  required List<Map<String, Object?>> missing,
}) => {
  'seriesTitle': title,
  'episode_number': '1x$episode',
  'episodeTitle': 'Pilot $episode',
  'missing_subtitles': missing,
  'sonarrSeriesId': series,
  'sonarrEpisodeId': episode,
};

Map<String, Object?> _language(
  String name,
  String code, {
  bool forced = false,
  bool hi = false,
}) => {'name': name, 'code2': code, 'code3': code, 'forced': forced, 'hi': hi};

Future<SubtitleWaitingRead> _readAll(Harness harness) =>
    succeed(_overview(harness).waiting());

Future<List<SubtitleWaiting>> _read(Harness harness) async =>
    (await _readAll(harness)).entries;

void main() {
  for (final version in versions) {
    group('Bazarr $version', () {
      test('groups the wanted episodes of one show into one entry', () async {
        final harness = Harness(version);

        final waiting = await _read(harness);

        final series = waiting
            .where((entry) => entry.media.kind == SubtitleKind.series)
            .toList();
        expect(series, hasLength(1));
        expect(series.single.media, const SubtitleMedia.series(1));
        final wanting = records('episodes_wanted', version).where(
          (record) => (record['missing_subtitles']! as List<Object?>)
              .cast<Map<String, Object?>>()
              .any((tag) => tag['forced'] != true && tag['hi'] != true),
        );
        expect(series.single.count, wanting.length);
        expect(series.single.count, greaterThan(1));
        expect(series.single.atLeast, isFalse);
        expect(
          series.single.title,
          records('episodes_wanted', version).first['seriesTitle'],
        );
        final codes = <String>[];
        for (final record in records('episodes_wanted', version)) {
          for (final tag
              in (record['missing_subtitles']! as List<Object?>)
                  .cast<Map<String, Object?>>()) {
            final code = tag['code2']! as String;
            if (tag['forced'] != true &&
                tag['hi'] != true &&
                !codes.contains(code)) {
              codes.add(code);
            }
          }
        }
        expect(series.single.languages.map((language) => language.code), codes);
        expect(series.single.languages.map((language) => language.name), [
          for (final code in codes)
            switch (code) {
              'en' => 'English',
              'fr' => 'French',
              'es' => 'Spanish',
              _ => fail('Unexpected language $code'),
            },
        ]);
      });

      test('lists a wanted film with the languages it lacks', () async {
        final harness = Harness(version);

        final waiting = await _read(harness);

        final movies = waiting
            .where((entry) => entry.media.kind == SubtitleKind.movie)
            .toList();
        expect(movies.map((entry) => entry.media), [
          const SubtitleMedia.movie(3),
          const SubtitleMedia.movie(2),
          const SubtitleMedia.movie(1),
        ]);
        expect(movies.map((entry) => entry.count), [1, 1, 1]);
        expect(
          movies.map(
            (entry) => entry.languages.map((language) => language.code),
          ),
          [
            ['fr', 'es'],
            ['fr', 'es'],
            ['en'],
          ],
        );
        expect(
          movies.first.title,
          records('movies_wanted', version).first['title'],
        );
      });

      test(
        'keeps the order of the wanted lists, shows and films apart',
        () async {
          final harness = Harness(version);

          final waiting = await _read(harness);

          expect(waiting.map((entry) => entry.media), [
            const SubtitleMedia.series(1),
            const SubtitleMedia.movie(3),
            const SubtitleMedia.movie(2),
            const SubtitleMedia.movie(1),
          ]);
        },
      );
    });
  }

  test('points a show at its poster and a film at its own', () async {
    final harness = Harness();

    final waiting = await _read(harness);

    expect(
      waiting.first.poster?.instancePath,
      contains('series/MediaCover/1/'),
    );
    expect(waiting.first.poster?.type, MediaImageType.poster);
    expect(waiting.first.poster?.refusalIsLocal, isTrue);
    expect(
      waiting[1].poster?.instancePath,
      'images/movies/MediaCover/3/poster-500.jpg',
    );
  });

  test('asks for the first page of each list once', () async {
    final harness = Harness();

    await _read(harness);

    expect(
      harness.server.sent,
      unorderedEquals(['GET movies/wanted', 'GET episodes/wanted']),
    );
    for (final request in harness.server.requests) {
      expect(queryOf(request)['start'], '0');
    }
    final lengths = {
      for (final request in harness.server.requests)
        asked(request): int.parse(queryOf(request)['length']!),
    };
    expect(lengths['GET movies/wanted'], 24);
    expect(lengths['GET episodes/wanted'], 200);
  });

  test(
    'puts the episodes of each show together in the order first seen',
    () async {
      final harness = Harness();
      harness.server.routes['GET episodes/wanted'] = jsonAnswer({
        'data': [
          _wanted(
            title: 'Alpha',
            series: 7,
            episode: 1,
            missing: [_language('Swedish', 'sv')],
          ),
          _wanted(
            title: 'Beta',
            series: 9,
            episode: 2,
            missing: [_language('Swedish', 'sv')],
          ),
          _wanted(
            title: 'Alpha',
            series: 7,
            episode: 3,
            missing: [_language('Danish', 'da'), _language('Swedish', 'sv')],
          ),
        ],
        'total': 3,
      });
      harness.server.routes['GET movies/wanted'] = jsonAnswer({
        'data': <Object?>[],
        'total': 0,
      });

      final waiting = await _read(harness);

      expect(waiting.map((entry) => (entry.title, entry.count)), [
        ('Alpha', 2),
        ('Beta', 1),
      ]);
      expect(waiting.first.languages.map((language) => language.code), [
        'sv',
        'da',
      ]);
    },
  );

  test(
    'leaves out what lacks only forced or hearing impaired subtitles',
    () async {
      final harness = Harness();
      harness.server.routes['GET episodes/wanted'] = jsonAnswer({
        'data': [
          _wanted(
            title: 'Alpha',
            series: 7,
            episode: 1,
            missing: [_language('Swedish', 'sv', forced: true)],
          ),
          _wanted(
            title: 'Alpha',
            series: 7,
            episode: 2,
            missing: [_language('Swedish', 'sv', hi: true)],
          ),
          _wanted(title: 'Alpha', series: 7, episode: 3, missing: []),
        ],
        'total': 3,
      });
      harness.server.routes['GET movies/wanted'] = jsonAnswer({
        'data': <Object?>[],
        'total': 0,
      });

      expect(await _read(harness), isEmpty);
    },
  );

  test('says a count is a floor when Bazarr lists more episodes', () async {
    final harness = Harness();
    harness.server.routes['GET episodes/wanted'] = jsonAnswer({
      'data': [
        _wanted(
          title: 'Alpha',
          series: 7,
          episode: 1,
          missing: [_language('Swedish', 'sv')],
        ),
      ],
      'total': 5000,
    });

    final waiting = await _read(harness);

    expect(waiting.first.atLeast, isTrue);
    expect(waiting.first.count, 1);
    expect(
      waiting.where((entry) => entry.media.kind == SubtitleKind.movie),
      everyElement(predicate<SubtitleWaiting>((entry) => !entry.atLeast)),
    );
  });

  test('fails when both lists fail', () async {
    final harness = Harness();
    harness.server.down = failedAnswer(const Unreachable());

    expect(await failureOf(_overview(harness).waiting()), isA<Unreachable>());
  });

  test('fails rather than say nothing waits when one list fails', () async {
    final harness = Harness();
    harness.server.routes['GET movies/wanted'] = failedAnswer(
      const Unreachable(),
    );
    harness.server.routes['GET episodes/wanted'] = jsonAnswer({
      'data': <Object?>[],
      'total': 0,
    });

    expect(await failureOf(_overview(harness).waiting()), isA<Unreachable>());
  });

  test('keeps what one list shows when the other fails', () async {
    final harness = Harness();
    harness.server.routes['GET episodes/wanted'] = failedAnswer(
      const Unreachable(),
    );

    final read = await _readAll(harness);

    expect(read.entries.map((entry) => entry.media), [
      const SubtitleMedia.movie(3),
      const SubtitleMedia.movie(2),
      const SubtitleMedia.movie(1),
    ]);
    expect(read.partial, isTrue);
  });

  test('says it is partial when the films fail and shows remain', () async {
    final harness = Harness();
    harness.server.routes['GET movies/wanted'] = failedAnswer(
      const Unreachable(),
    );

    final read = await _readAll(harness);

    expect(read.entries.map((entry) => entry.media), [
      const SubtitleMedia.series(1),
    ]);
    expect(read.partial, isTrue);
  });

  test('is not partial when both lists answer', () async {
    final read = await _readAll(Harness());

    expect(read.entries, isNotEmpty);
    expect(read.partial, isFalse);
  });

  test('reads an empty answer as nothing waiting', () async {
    final harness = Harness();
    for (final route in ['GET movies/wanted', 'GET episodes/wanted']) {
      harness.server.routes[route] = jsonAnswer({
        'data': <Object?>[],
        'total': 0,
      });
    }

    expect(await _read(harness), isEmpty);
  });
}
