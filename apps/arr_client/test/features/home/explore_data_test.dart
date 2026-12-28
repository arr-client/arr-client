library;

import 'dart:convert';
import 'dart:io';

import 'package:arr_client/features/calendar/service_answer.dart';
import 'package:arr_client/features/home/explore_data.dart';
import 'package:arr_client/features/home/library_suggestions.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/src/models/movie_record.dart';
import 'package:sonarr/src/models/series_record.dart';

final _read = DateTime.utc(2026, 12, 20, 8);

ExploreTitle _title(
  LibraryItem item, {
  String instanceId = 'films',
  DateTime? readAt,
}) => (instanceId: instanceId, item: item, readAt: readAt ?? _read);

Movie _movie(
  int id, {
  String? title,
  int? minutes,
  List<String> genres = const [],
  int? year,
  String instance = 'films',
}) => Movie(
  ref: ItemRef(instanceId: instance, kind: MediaKind.movie, remoteId: id),
  title: title ?? 'Film $id',
  sortTitle: title ?? 'Film $id',
  monitored: true,
  state: ItemState.downloaded,
  year: year,
  runtime: minutes == null ? null : Duration(minutes: minutes),
  genres: genres,
);

Series _series(
  int id, {
  List<String> genres = const [],
  int? minutes,
  String? title,
}) => Series(
  ref: ItemRef(instanceId: 'shows', kind: MediaKind.series, remoteId: id),
  title: title ?? 'Show $id',
  sortTitle: title ?? 'Show $id',
  monitored: true,
  state: ItemState.downloaded,
  runtime: minutes == null ? null : Duration(minutes: minutes),
  genres: genres,
);

Artist _artist(int id, {List<String> genres = const []}) => Artist(
  ref: ItemRef(instanceId: 'music', kind: MediaKind.artist, remoteId: id),
  title: 'Artist $id',
  sortTitle: 'Artist $id',
  monitored: true,
  state: ItemState.downloaded,
  genres: genres,
);

Album _album(int id, {List<String> genres = const []}) => Album(
  ref: ItemRef(instanceId: 'music', kind: MediaKind.album, remoteId: id),
  title: 'Album $id',
  sortTitle: 'Album $id',
  monitored: true,
  state: ItemState.downloaded,
  genres: genres,
);

Book _book(int id, {List<String> genres = const []}) => Book(
  ref: ItemRef(instanceId: 'books', kind: MediaKind.book, remoteId: id),
  title: 'Book $id',
  sortTitle: 'Book $id',
  monitored: true,
  state: ItemState.downloaded,
  genres: genres,
);

List<ExploreTitle> _all(Iterable<LibraryItem> items, {String? instance}) => [
  for (final item in items) _title(item, instanceId: instance ?? 'films'),
];

List<Object?> _jsonOf(String path) =>
    jsonDecode(File(path).readAsStringSync()) as List<Object?>;

List<String> _names(List<ExploreGenre> genres) => [
  for (final genre in genres) genre.name,
];

Map<String, int> _counts(List<ExploreGenre> genres) => {
  for (final genre in genres) genre.name: genre.count,
};

Map<ExploreLength, int> _lengthCounts(List<ExploreLengthGroup> lengths) => {
  for (final length in lengths) length.length: length.count,
};

void main() {
  group('genres', () {
    test('are grouped by name, most titles first, then by name', () {
      final titles = _all([
        for (var i = 1; i <= 5; i++) _movie(i, genres: ['Drama']),
        for (var i = 6; i <= 9; i++) _movie(i, genres: ['Comedy']),
        for (var i = 10; i <= 13; i++) _movie(i, genres: ['Action']),
        for (var i = 14; i <= 16; i++) _movie(i, genres: ['Western']),
      ]);

      final genres = exploreGenres(titles);

      expect(_names(genres), ['Drama', 'Action', 'Comedy', 'Western']);
      expect(_counts(genres), {
        'Drama': 5,
        'Action': 4,
        'Comedy': 4,
        'Western': 3,
      });
    });

    test('with the same count are ordered by name, not by first seen', () {
      final titles = _all([
        for (var i = 1; i <= 3; i++)
          _movie(i, title: 'A $i', genres: ['Western']),
        for (var i = 4; i <= 6; i++)
          _movie(i, title: 'B $i', genres: ['Action']),
        for (var i = 7; i <= 9; i++)
          _movie(i, title: 'C $i', genres: ['mystery']),
      ]);

      expect(_names(exploreGenres(titles)), ['Action', 'mystery', 'Western']);
    });

    test('need at least three titles', () {
      final titles = _all([
        _movie(1, genres: ['Drama']),
        _movie(2, genres: ['Drama']),
        _movie(3, genres: ['Comedy']),
        _movie(4, genres: ['Comedy']),
        _movie(5, genres: ['Comedy']),
      ]);

      expect(_names(exploreGenres(titles)), ['Comedy']);
    });

    test('are at most eight', () {
      final titles = _all([
        for (var genre = 1; genre <= 10; genre++)
          for (var i = 0; i < 3 + (10 - genre); i++)
            _movie(genre * 100 + i, genres: ['Genre $genre']),
      ]);

      final genres = exploreGenres(titles);

      expect(genres, hasLength(8));
      expect(_names(genres), [for (var g = 1; g <= 8; g++) 'Genre $g']);
    });

    test('match whatever the case or spacing', () {
      final titles = _all([
        _movie(1, genres: ['Comedy']),
        _movie(2, genres: ['comedy']),
        _movie(3, genres: ['  COMEDY ']),
        _movie(4, genres: ['Comedy']),
      ]);

      final genres = exploreGenres(titles);

      expect(genres, hasLength(1));
      expect(genres.single.count, 4);
      expect(genres.single.name, 'Comedy');
    });

    test(
      'keep the spelling most titles use, then the first alphabetically',
      () {
        expect(
          exploreGenres(
            _all([
              _movie(1, genres: ['sci-fi']),
              _movie(2, genres: ['Sci-Fi']),
              _movie(3, genres: ['Sci-Fi']),
            ]),
          ).single.name,
          'Sci-Fi',
        );
        expect(
          exploreGenres(
            _all([
              _movie(1, genres: ['sci-fi']),
              _movie(2, genres: ['Sci-Fi']),
              _movie(3, genres: ['Sci-Fi']),
              _movie(4, genres: ['sci-fi']),
            ]),
          ).single.name,
          'Sci-Fi',
        );
      },
    );

    test('count a title once however often it names the genre', () {
      final titles = _all([
        _movie(1, genres: ['Drama', 'drama', ' Drama']),
        _movie(2, genres: ['Drama']),
      ]);

      expect(exploreGenres(titles), isEmpty);
    });

    test('count the same title held by two services once', () {
      final titles = [
        ..._all([
          _movie(1, title: 'Twin', year: 2001, genres: ['Drama']),
          _movie(2, genres: ['Drama']),
        ]),
        ..._all([
          _movie(
            7,
            title: 'twin',
            year: 2001,
            genres: ['Drama'],
            instance: 'second',
          ),
        ], instance: 'second'),
      ];

      expect(exploreGenres(titles), isEmpty);
      expect(
        exploreGenres([
          ...titles,
          _title(_movie(3, genres: ['Drama'])),
        ]).single.count,
        3,
      );
    });

    test('a film and a series of the same title and year are both counted', () {
      final titles = [
        _title(_movie(1, title: 'Same', year: 2000, genres: ['Drama'])),
        _title(_series(2, title: 'Same', genres: ['Drama'])),
        _title(_movie(3, title: 'Other', genres: ['Drama'])),
      ];
      final withYear = [
        _title(_movie(1, title: 'Same', year: 2000, genres: ['Drama'])),
        _title(
          Series(
            ref: const ItemRef(
              instanceId: 'shows',
              kind: MediaKind.series,
              remoteId: 2,
            ),
            title: 'Same',
            sortTitle: 'Same',
            monitored: true,
            state: ItemState.downloaded,
            year: 2000,
            genres: const ['Drama'],
          ),
        ),
        _title(_movie(3, title: 'Other', genres: ['Drama'])),
      ];

      expect(_counts(exploreGenres(titles)), {'Drama': 3});
      expect(_counts(exploreGenres(withYear)), {'Drama': 3});
      final rails = exploreRails(withYear, const ExploreChoice.genre('Drama'));
      expect(
        [for (final rail in rails) rail.kind],
        [MediaKind.movie, MediaKind.series],
      );
    });

    test('a title with spaces around it is the same title', () {
      final titles = [
        _title(_movie(1, title: 'Twin', year: 2001, genres: ['Drama'])),
        _title(
          _movie(
            2,
            title: '  Twin ',
            year: 2001,
            genres: ['Drama'],
            instance: 'second',
          ),
          instanceId: 'second',
        ),
        _title(_movie(3, title: 'Other', genres: ['Drama'])),
        _title(_movie(4, title: 'Another', genres: ['Drama'])),
      ];

      expect(_counts(exploreGenres(titles)), {'Drama': 3});
    });

    test('rails sort titles without regard to case', () {
      final titles = _all([
        _movie(1, title: 'banana', genres: ['Drama']),
        _movie(2, title: 'Apple', genres: ['Drama']),
        _movie(3, title: 'cherry', genres: ['Drama']),
        _movie(4, title: 'Damson', genres: ['Drama']),
      ]);

      final rails = exploreRails(titles, const ExploreChoice.genre('Drama'));

      expect(
        [for (final t in rails.single.titles) t.item.title],
        ['Apple', 'banana', 'cherry', 'Damson'],
      );
    });

    test('blank genres are ignored', () {
      final titles = _all([
        for (var i = 1; i <= 4; i++) _movie(i, genres: ['', '   ']),
      ]);

      expect(exploreGenres(titles), isEmpty);
    });

    test('are taken from series, music and books too', () {
      final titles = [
        ..._all([
          _series(1, genres: ['Drama']),
          _series(2, genres: ['Drama']),
        ]),
        _title(_artist(3, genres: ['Drama'])),
        _title(_album(4, genres: ['Rock'])),
        _title(_book(5, genres: ['Rock'])),
        _title(_book(6, genres: ['Rock'])),
      ];

      expect(_counts(exploreGenres(titles)), {'Drama': 3, 'Rock': 3});
    });
  });

  group('lengths', () {
    test('split at 100 and 130 minutes, both ends inside the middle', () {
      expect(lengthOf(_movie(1, minutes: 99)), ExploreLength.short);
      expect(lengthOf(_movie(2, minutes: 100)), ExploreLength.medium);
      expect(lengthOf(_movie(3, minutes: 130)), ExploreLength.medium);
      expect(lengthOf(_movie(4, minutes: 131)), ExploreLength.long);
      expect(lengthOf(_movie(5, minutes: 1)), ExploreLength.short);
      expect(lengthOf(_movie(6, minutes: 400)), ExploreLength.long);
    });

    test('a movie without a runtime is in none', () {
      expect(lengthOf(_movie(1)), isNull);
      expect(lengthOf(_movie(2, minutes: 0)), isNull);
      expect(runtimeOf(_movie(3, minutes: 0)), isNull);
    });

    test('a series has no film length even when it has a runtime', () {
      expect(lengthOf(_series(1, minutes: 45)), isNull);
      expect(lengthOf(_series(2, minutes: 150)), isNull);
      final titles = _all([
        for (var i = 1; i <= 5; i++) _series(i, minutes: 45),
      ]);

      expect(exploreLengths(titles), isEmpty);
    });

    test('are counted per bucket and each needs three movies', () {
      final titles = _all([
        _movie(1, minutes: 90),
        _movie(2, minutes: 99),
        _movie(3, minutes: 60),
        _movie(4, minutes: 100),
        _movie(5, minutes: 130),
        _movie(6, minutes: 131),
        _movie(7, minutes: 150),
        _movie(8, minutes: 180),
        _movie(9),
        _movie(10, minutes: 0),
      ]);

      final lengths = exploreLengths(titles);

      expect(_lengthCounts(lengths), {
        ExploreLength.short: 3,
        ExploreLength.long: 3,
      });
      expect(
        [for (final length in lengths) length.length],
        [ExploreLength.short, ExploreLength.long],
      );
    });

    test('the middle bucket counts 100 and 130', () {
      final titles = _all([
        _movie(1, minutes: 100),
        _movie(2, minutes: 115),
        _movie(3, minutes: 130),
      ]);

      expect(_lengthCounts(exploreLengths(titles)), {ExploreLength.medium: 3});
    });

    test('count the same movie held twice once', () {
      final titles = [
        _title(_movie(1, title: 'Same', year: 2000, minutes: 90)),
        _title(
          _movie(9, title: 'Same', year: 2000, minutes: 90, instance: 'b'),
          instanceId: 'b',
        ),
        _title(_movie(2, minutes: 90)),
      ];

      expect(exploreLengths(titles), isEmpty);
    });
  });

  group('rails', () {
    test('hold one rail per kind, in a fixed order, each by title', () {
      final titles = [
        _title(_book(1, genres: ['Drama'])),
        _title(_album(2, genres: ['Drama'])),
        _title(_artist(3, genres: ['Drama'])),
        _title(_series(4, genres: ['Drama'], title: 'B Show')),
        _title(_series(5, genres: ['Drama'], title: 'A Show')),
        _title(_movie(6, genres: ['Drama'], title: 'Zed')),
        _title(_movie(7, genres: ['Drama'], title: 'Alpha')),
        _title(_movie(8, genres: ['Comedy'], title: 'Other')),
      ];

      final rails = exploreRails(titles, const ExploreChoice.genre('Drama'));

      expect(
        [for (final rail in rails) rail.kind],
        [
          MediaKind.movie,
          MediaKind.series,
          MediaKind.artist,
          MediaKind.album,
          MediaKind.book,
        ],
      );
      expect([for (final t in rails[0].titles) t.item.title], ['Alpha', 'Zed']);
      expect(
        [for (final t in rails[1].titles) t.item.title],
        ['A Show', 'B Show'],
      );
    });

    test('the genre is found whatever its case', () {
      final titles = _all([
        _movie(1, genres: ['comedy']),
        _movie(2, genres: ['COMEDY']),
        _movie(3, genres: ['Drama']),
      ]);

      final rails = exploreRails(titles, const ExploreChoice.genre('Comedy'));

      expect(rails.single.titles, hasLength(2));
    });

    test('show no title twice in one rail', () {
      final titles = [
        _title(_movie(1, title: 'Twin', year: 1999, genres: ['Drama'])),
        _title(
          _movie(
            2,
            title: 'TWIN',
            year: 1999,
            genres: ['Drama'],
            instance: 'second',
          ),
          instanceId: 'second',
        ),
        _title(_movie(3, title: 'Twin', year: 2020, genres: ['Drama'])),
      ];

      final rails = exploreRails(titles, const ExploreChoice.genre('Drama'));

      expect(rails.single.titles, hasLength(2));
    });

    test('a length choice holds movies of that length only', () {
      final titles = [
        _title(_movie(1, minutes: 90, genres: ['Drama'])),
        _title(_movie(2, minutes: 120)),
        _title(_movie(3)),
        _title(_series(4, minutes: 45)),
        _title(_series(5, minutes: 90)),
      ];

      final rails = exploreRails(
        titles,
        const ExploreChoice.lengthOf(ExploreLength.short),
      );

      expect(rails, hasLength(1));
      expect(rails.single.kind, MediaKind.movie);
      expect([for (final t in rails.single.titles) t.item.ref.remoteId], [1]);
    });

    test('a name nothing holds has no rails', () {
      final titles = _all([
        _movie(1, genres: ['Drama']),
      ]);

      expect(
        exploreRails(titles, const ExploreChoice.genre('Horror')),
        isEmpty,
      );
      expect(
        exploreRails(titles, const ExploreChoice.lengthOf(ExploreLength.long)),
        isEmpty,
      );
    });
  });

  group('the choices', () {
    ServiceAnswers<SavedItem> answers(
      List<LibraryItem> items, {
      DateTime? readAt,
    }) => [
      ServiceAnswer(
        instanceId: 'films',
        name: 'Films',
        loading: false,
        value: [
          for (final item in items) (item: item, readAt: readAt ?? _read),
        ],
      ),
    ];

    test('are none for a library not read yet or without any', () {
      expect(exploreChoices(null).isEmpty, isTrue);
      expect(exploreChoices(answers([])).isEmpty, isTrue);
      expect(
        exploreChoices([
          const ServiceAnswer<SavedItem>(
            instanceId: 'films',
            name: 'Films',
            loading: true,
          ),
        ]).isEmpty,
        isTrue,
      );
    });

    test('are none for titles with no genre and no length', () {
      expect(
        exploreChoices(answers([for (var i = 1; i <= 9; i++) _movie(i)]))
            .isEmpty,
        isTrue,
      );
    });

    test('are none for a genre of two titles', () {
      final choices = exploreChoices(
        answers([
          _movie(1, genres: ['Drama']),
          _movie(2, genres: ['Drama']),
        ]),
      );

      expect(choices.isEmpty, isTrue);
      expect(choices.readAt, isNull);
    });

    test('carry the oldest read time', () {
      final early = DateTime.utc(2026, 12, 1);
      final choices = exploreChoices([
        ServiceAnswer(
          instanceId: 'films',
          name: 'Films',
          loading: false,
          value: [
            for (var i = 1; i <= 3; i++)
              (item: _movie(i, genres: ['Drama']), readAt: _read),
          ],
        ),
        ServiceAnswer(
          instanceId: 'shows',
          name: 'Shows',
          loading: false,
          value: [
            (item: _series(9, genres: ['Drama']), readAt: early),
          ],
        ),
      ]);

      expect(choices.readAt, early);
      expect(choices.genres.single.count, 4);
    });

    test('leave out kinds that are not shown', () {
      final author = Author(
        ref: const ItemRef(
          instanceId: 'books',
          kind: MediaKind.author,
          remoteId: 1,
        ),
        title: 'Author',
        sortTitle: 'Author',
        monitored: true,
        state: ItemState.downloaded,
        genres: const ['Drama'],
      );

      expect(
        exploreTitles(
          answers([
            author,
            _movie(2, genres: ['Drama']),
          ]),
        ),
        hasLength(1),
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

    test('Radarr movies group by genre and by length', () {
      final titles = _all(movies());

      final genres = exploreGenres(titles);
      final lengths = exploreLengths(titles);

      expect(_counts(genres), {'redacted-81': 5, 'redacted-20': 4});
      expect(_names(genres), ['redacted-81', 'redacted-20']);
      expect(_lengthCounts(lengths), {ExploreLength.short: 5});
    });

    test('a Radarr movie with a zero runtime is in no length', () {
      final zero = movies().where((movie) => movie.runtime == null).toList();

      expect(zero, hasLength(1));
      expect(lengthOf(zero.single), isNull);
    });

    test('Sonarr series group by genre and are offered no length', () {
      final titles = _all(shows(), instance: 'shows');

      final genres = exploreGenres(titles);

      expect(_counts(genres), {
        'redacted-15': 4,
        'redacted-16': 4,
        'redacted-307': 3,
      });
      expect(exploreLengths(titles), isEmpty);
      expect(shows().every((show) => show.runtime != null), isTrue);
    });

    test('both together keep each genre and show a rail per kind', () {
      final titles = [..._all(movies()), ..._all(shows(), instance: 'shows')];

      final choices = exploreChoices([
        ServiceAnswer(
          instanceId: 'films',
          name: 'Films',
          loading: false,
          value: [
            for (final title in titles) (item: title.item, readAt: _read),
          ],
        ),
      ]);

      expect(choices.genres, hasLength(5));
      expect(choices.genres.first.name, 'redacted-81');
      expect(choices.lengths.single.length, ExploreLength.short);
      final rails = exploreRails(
        titles,
        const ExploreChoice.genre('redacted-81'),
      );
      expect([for (final rail in rails) rail.kind], [MediaKind.movie]);
    });
  });
}
