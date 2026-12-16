import 'dart:io';

import 'package:bazarr/src/models/poster_image.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';
import 'support.dart';

ServiceRequest _get(
  String path, {
  HttpMethod method = HttpMethod.get,
  Map<String, List<String>> query = const {},
}) => ServiceRequest(method, path, query: query);

bool _permits(String path) {
  try {
    return allowList.permits(_get(path));
  } on ArgumentError {
    return false;
  }
}

MediaImage? _read(
  Object? field, {
  SubtitleKind kind = SubtitleKind.series,
  int id = 7,
}) => recordedPoster(field, kind: kind, id: id);

void main() {
  for (final version in versions) {
    group('Bazarr $version', () {
      test('draws the poster of a series from its record', () async {
        final harness = Harness(version);
        harness.server.routes['GET series'] = jsonAnswer(
          fixture('series_artwork', version),
        );

        final page = await succeed(harness.subtitles.browseSeries());

        final poster = page.items.single.poster!;
        expect(
          poster.instancePath,
          'images/series/MediaCover/7/poster-250.jpg',
        );
        expect(poster.refusalIsLocal, isTrue);
        expect(poster.remoteUrl, isNull);
        expect(allowList.permits(_get(poster.instancePath!)), isTrue);
      });

      test('draws the poster of a movie without its query', () async {
        final harness = Harness(version);
        harness.server.routes['GET movies'] = jsonAnswer(
          fixture('movies_artwork', version),
        );

        final page = await succeed(harness.subtitles.browseMovies());

        final poster = page.items.single.poster!;
        expect(
          poster.instancePath,
          'images/movies/MediaCover/9/poster-500.jpg',
        );
        expect(poster.refusalIsLocal, isTrue);
        expect(allowList.permits(_get(poster.instancePath!)), isTrue);
      });

      test('has no poster where the record names none', () async {
        final harness = Harness(version);

        final page = await succeed(harness.subtitles.browseSeries());

        expect(page.items.map((title) => title.poster), everyElement(isNull));
      });
    });
  }

  group('the recorded picture', () {
    for (final (version, name) in [
      ('1.6.2', 'poster_series'),
      ('1.6.2', 'poster_movies'),
      ('1.5.0', 'poster_series'),
    ]) {
      test('$name of $version starts as a PNG within the size limit', () {
        final bytes = File('test/fixtures/$version/$name.png')
            .readAsBytesSync();
        expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
        expect(bytes.length, lessThan(ResponseLimit.artwork));
      });
    }
  });

  group('the poster of a record', () {
    test('is rebuilt from its parts, whatever precedes the route', () {
      expect(
        _read('/bazarr/images/series/MediaCover/7/poster-250.jpg')!
            .instancePath,
        'images/series/MediaCover/7/poster-250.jpg',
      );
      expect(
        _read('/images/series/MediaCover/7/poster.jpg?lastWrite=1')!
            .instancePath,
        'images/series/MediaCover/7/poster.jpg',
      );
    });

    test('is refused when it is not exactly that shape', () {
      for (final field in <Object?>[
        null,
        42,
        '',
        'http://nas.invalid/images/series/MediaCover/7/poster-250.jpg',
        '//nas.invalid/images/series/MediaCover/7/poster-250.jpg',
        'https://nas.invalid:8080/images/series/MediaCover/7/poster-250.jpg',
        '/images/series/MediaCover/7/../8/poster-250.jpg',
        '/images/series/MediaCover/7/poster-250.jpg/extra',
        '/images/series/MediaCover/7/poster-250.png',
        '/images/series/MediaCover/7/fanart.jpg',
        '/images/series/MediaCover/7/poster-1000.jpg',
        '/images/series/MediaCover/seven/poster-250.jpg',
        '/images/series/MediaCover/7/poster-250.jpg?apikey=abc',
        '/images/series/MediaCover/7/poster-250.jpg?lastWrite=1&apikey=abc',
        '/images/series/MediaCover/7/poster-250.jpg#frag',
        '/images/other/MediaCover/7/poster-250.jpg',
        '/images/series/Other/7/poster-250.jpg',
        '/images/series/MediaCover/7/poster-250.jpg\n/images/series',
        '/images/series/MediaCover/%2e%2e/poster-250.jpg',
      ]) {
        expect(_read(field), isNull, reason: '$field');
      }
    });

    test('is refused for another kind or another id', () {
      expect(_read('/images/movies/MediaCover/7/poster-500.jpg'), isNull);
      expect(_read('/images/series/MediaCover/8/poster-250.jpg'), isNull);
      expect(
        _read(
          '/images/series/MediaCover/7/poster-250.jpg',
          kind: SubtitleKind.movie,
        ),
        isNull,
      );
    });
  });

  group('the poster of a wanted title', () {
    test('is built from its ids alone', () {
      expect(
        wantedPoster(const SubtitleMedia.movie(9))!.instancePath,
        'images/movies/MediaCover/9/poster-500.jpg',
      );
      expect(
        wantedPoster(const SubtitleMedia.episode(seriesId: 7, episodeId: 71))!
            .instancePath,
        'images/series/MediaCover/7/poster-250.jpg',
      );
      expect(
        wantedPoster(const SubtitleMedia.series(7))!.refusalIsLocal,
        isTrue,
      );
    });

    test('passes the allow-list', () {
      for (final media in [
        const SubtitleMedia.movie(9),
        const SubtitleMedia.episode(seriesId: 7, episodeId: 71),
      ]) {
        expect(_permits(wantedPoster(media)!.instancePath!), isTrue);
      }
    });
  });

  group('the allow-list for pictures', () {
    test('permits the numbered cover of a series or a movie', () {
      for (final path in [
        'images/series/MediaCover/7/poster.jpg',
        'images/series/MediaCover/7/poster-250.jpg',
        'images/movies/MediaCover/9/poster-500.jpg',
      ]) {
        expect(_permits(path), isTrue, reason: path);
      }
    });

    test('permits nothing else under images', () {
      for (final path in [
        'images/series/MediaCover/seven/poster-250.jpg',
        'images/series/MediaCover/example.com/poster-250.jpg',
        'images/series/MediaCover/7/poster-250.jpg/extra',
        'images/series/MediaCover/7',
        'images/series/MediaCover/poster-250.jpg',
        'images/series/MediaCover/7/fanart.jpg',
        'images/series/MediaCover/7/poster-1000.jpg',
        'images/series/MediaCover/7/poster-250.png',
        'images/episodes/MediaCover/7/poster-250.jpg',
        'images/series/Other/7/poster-250.jpg',
        'images/series/sonarr/MediaCover/7/poster-250.jpg',
        'images/series',
        'images/system/logo.png',
        'images/series/MediaCover/7/poster-250.jpg.',
        'images/series/MediaCover/7/poster%2D250.jpg',
        'images/series/MediaCover/7/%2e%2e',
      ]) {
        expect(_permits(path), isFalse, reason: path);
      }
    });

    test('refuses a way out of the folder', () {
      for (final path in [
        'images/series/MediaCover/7/../8/poster-250.jpg',
        'images/series/MediaCover/./7/poster-250.jpg',
        '../images/series/MediaCover/7/poster-250.jpg',
        r'images/series/MediaCover/7\poster-250.jpg',
        'images/series/MediaCover/7/poster-250.jpg?x=1',
        'http://nas.invalid/images/series/MediaCover/7/poster-250.jpg',
        '/images/series/MediaCover/7/poster-250.jpg',
      ]) {
        expect(_permits(path), isFalse, reason: path);
      }
    });

    test('permits reading only', () {
      for (final method in [
        HttpMethod.post,
        HttpMethod.put,
        HttpMethod.patch,
        HttpMethod.delete,
      ]) {
        expect(
          allowList.permits(
            _get('images/series/MediaCover/7/poster-250.jpg', method: method),
          ),
          isFalse,
          reason: method.name,
        );
      }
    });

    test('permits no query', () {
      for (final name in ['apikey', 'lastWrite', 'h', 'x']) {
        expect(
          allowList.permits(
            _get(
              'images/series/MediaCover/7/poster-250.jpg',
              query: {
                name: ['1'],
              },
            ),
          ),
          isFalse,
          reason: name,
        );
      }
    });
  });
}
