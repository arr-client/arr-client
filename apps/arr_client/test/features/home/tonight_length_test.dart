library;

import 'dart:convert';
import 'dart:io';

import 'package:arr_client/features/home/explore_data.dart';
import 'package:arr_client/features/home/tonight_length.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/src/models/movie_record.dart';
import 'package:sonarr/src/models/series_record.dart';

Movie _movie(int id, {Duration? runtime, List<String> genres = const []}) =>
    Movie(
      ref: ItemRef(instanceId: 'films', kind: MediaKind.movie, remoteId: id),
      title: 'Film $id',
      sortTitle: 'Film $id',
      monitored: true,
      state: ItemState.downloaded,
      runtime: runtime,
      genres: genres,
    );

Series _series(int id, {Duration? runtime, List<String> genres = const []}) =>
    Series(
      ref: ItemRef(instanceId: 'shows', kind: MediaKind.series, remoteId: id),
      title: 'Show $id',
      sortTitle: 'Show $id',
      monitored: true,
      state: ItemState.downloaded,
      runtime: runtime,
      genres: genres,
    );

Album _album(int id) => Album(
  ref: ItemRef(instanceId: 'music', kind: MediaKind.album, remoteId: id),
  title: 'Album $id',
  sortTitle: 'Album $id',
  monitored: true,
  state: ItemState.downloaded,
  genres: const ['Rock'],
);

Duration _min(int minutes) => Duration(minutes: minutes);

bool _admits(LibraryItem item, TonightLength length) =>
    tonightLengthAdmits(item, length);

List<Object?> _jsonOf(String path) =>
    jsonDecode(File(path).readAsStringSync()) as List<Object?>;

void main() {
  group('the length buckets are the ones Explore uses', () {
    test('a film of 99 minutes is short, 100 and 130 are neither short '
        'nor long, 131 is long', () {
      expect(exploreShortBelow, 100);
      expect(exploreLongAbove, 130);
      expect(_admits(_movie(1, runtime: _min(99)), TonightLength.short), true);
      expect(
        _admits(_movie(1, runtime: _min(100)), TonightLength.short),
        false,
      );
      expect(
        _admits(_movie(1, runtime: _min(101)), TonightLength.short),
        false,
      );
      expect(_admits(_movie(1, runtime: _min(129)), TonightLength.long), false);
      expect(_admits(_movie(1, runtime: _min(130)), TonightLength.long), false);
      expect(_admits(_movie(1, runtime: _min(131)), TonightLength.long), true);
      expect(_admits(_movie(1, runtime: _min(100)), TonightLength.long), false);
      expect(
        _admits(_movie(1, runtime: _min(131)), TonightLength.short),
        false,
      );
    });

    test('every runtime from 0 to 240 minutes agrees with Explore', () {
      for (var minutes = 0; minutes <= 240; minutes++) {
        final film = _movie(1, runtime: _min(minutes));
        final length = lengthOf(film);
        expect(
          _admits(film, TonightLength.short),
          length == ExploreLength.short,
          reason: '$minutes min short',
        );
        expect(
          _admits(film, TonightLength.long),
          length == ExploreLength.long,
          reason: '$minutes min long',
        );
      }
    });

    test('a film of 99 minutes 59 seconds is short like in Explore', () {
      final film = _movie(1, runtime: const Duration(minutes: 99, seconds: 59));

      expect(
        _admits(film, TonightLength.short),
        lengthOf(film) == ExploreLength.short,
      );
      expect(_admits(film, TonightLength.short), true);
    });
  });

  group('short episodes', () {
    test('29 minutes is short, 30 and 31 are not', () {
      expect(tonightShortEpisodeBelow, 30);
      expect(
        _admits(_series(1, runtime: _min(29)), TonightLength.episodes),
        true,
      );
      expect(
        _admits(_series(1, runtime: _min(30)), TonightLength.episodes),
        false,
      );
      expect(
        _admits(_series(1, runtime: _min(31)), TonightLength.episodes),
        false,
      );
      expect(
        _admits(_series(1, runtime: _min(1)), TonightLength.episodes),
        true,
      );
    });

    test('a series is never under or over a film length, and a film is '
        'never a short episode', () {
      for (final minutes in [20, 60, 99, 140, 200]) {
        expect(
          _admits(_series(1, runtime: _min(minutes)), TonightLength.short),
          false,
        );
        expect(
          _admits(_series(1, runtime: _min(minutes)), TonightLength.long),
          false,
        );
      }
      expect(
        _admits(_movie(1, runtime: _min(20)), TonightLength.episodes),
        false,
      );
    });

    test('the runtime of a series is the length of one episode, never a '
        'season total', () {
      final show = _series(1, runtime: _min(25));

      expect(tonightRuntimeOf(show), _min(25));
      expect(_admits(show, TonightLength.episodes), true);
    });
  });

  group('titles whose length is not known', () {
    test('stay under Any and are left out when a length is chosen', () {
      for (final unknown in <LibraryItem>[
        _movie(1),
        _movie(2, runtime: Duration.zero),
        _series(3),
        _series(4, runtime: Duration.zero),
      ]) {
        expect(_admits(unknown, TonightLength.any), true);
        expect(_admits(unknown, TonightLength.short), false);
        expect(_admits(unknown, TonightLength.long), false);
        expect(_admits(unknown, TonightLength.episodes), false);
        expect(tonightRuntimeOf(unknown), isNull);
      }
    });

    test('an album has no length and is left out of every length', () {
      final album = _album(1);

      expect(tonightRuntimeOf(album), isNull);
      expect(_admits(album, TonightLength.short), false);
      expect(_admits(album, TonightLength.episodes), false);
    });
  });

  group('the choices', () {
    test('are empty when no title has a length, so the row is hidden', () {
      expect(tonightLengthChoices([_movie(1), _series(2)]), isEmpty);
      expect(tonightLengthChoices(const []), isEmpty);
      expect(
        tonightLengthChoices([_movie(1, runtime: Duration.zero), _album(2)]),
        isEmpty,
      );
    });

    test('offer film lengths when a film has a length', () {
      expect(tonightLengthChoices([_movie(1, runtime: _min(90))]), [
        TonightLength.any,
        TonightLength.short,
        TonightLength.long,
      ]);
    });

    test('offer short episodes when a series has a length', () {
      expect(tonightLengthChoices([_series(1, runtime: _min(45))]), [
        TonightLength.any,
        TonightLength.episodes,
      ]);
    });

    test('offer all of them when both have one', () {
      expect(
        tonightLengthChoices([
          _movie(1, runtime: _min(90)),
          _series(2, runtime: _min(45)),
        ]),
        TonightLength.values,
      );
    });

    test('a series with a length does not offer the film lengths', () {
      expect(tonightLengthChoices([_movie(1), _series(2, runtime: _min(45))]), [
        TonightLength.any,
        TonightLength.episodes,
      ]);
    });
  });

  group('the genre', () {
    test('is the first one, trimmed', () {
      expect(
        tonightGenreOf(_movie(1, genres: const ['  Thriller ', 'Drama'])),
        'Thriller',
      );
    });

    test('skips blank ones and is null when there is none', () {
      expect(
        tonightGenreOf(_movie(1, genres: const ['', '  ', 'Drama'])),
        'Drama',
      );
      expect(tonightGenreOf(_movie(1)), isNull);
      expect(tonightGenreOf(_series(1, genres: const [' '])), isNull);
    });

    test('of a series is its first genre', () {
      expect(
        tonightGenreOf(_series(1, genres: const ['Comedy', 'Drama'])),
        'Comedy',
      );
    });
  });

  group('recorded fixtures', () {
    const radarr =
        '../../packages/modules/radarr/test/fixtures/7.0.3.10918/movie.json';
    const sonarr =
        '../../packages/modules/sonarr/test/fixtures/5.0.0.3041/series.json';

    List<Movie> movies() => [
      for (final record in _jsonOf(radarr))
        readMovie(
          record! as JsonObject,
          instanceId: 'films',
          state: ItemState.downloaded,
        ),
    ];

    List<Series> shows() => [
      for (final record in _jsonOf(sonarr))
        readSeries(
          record! as JsonObject,
          ItemRef(
            instanceId: 'shows',
            kind: MediaKind.series,
            remoteId: (record as JsonObject)['id']! as int,
          ),
          ItemState.downloaded,
        ),
    ];

    test('five Radarr films are short, one is long and one has no length', () {
      final found = movies();

      expect(found.where((m) => _admits(m, TonightLength.short)), hasLength(5));
      expect(found.where((m) => _admits(m, TonightLength.long)), hasLength(1));
      expect(
        found.where((m) => tonightRuntimeOf(m) == null).single.ref.remoteId,
        5,
      );
      expect(tonightRuntimeOf(found[3]), _min(148));
    });

    test('two Sonarr series have short episodes, the one of 30 minutes does '
        'not', () {
      final found = shows();

      expect(
        [
          for (final show in found)
            if (_admits(show, TonightLength.episodes)) show.ref.remoteId,
        ],
        [1, 4],
      );
      expect(tonightRuntimeOf(found[4]), _min(30));
      expect(tonightRuntimeOf(found[1]), _min(48));
    });

    test('the first genre of a recorded film and series', () {
      expect(tonightGenreOf(movies().first), 'redacted-20');
      expect(tonightGenreOf(shows().first), 'redacted-306');
    });
  });
}
