library;

import 'package:arr_client/features/calendar/service_answer.dart';
import 'package:arr_client/features/home/library_numbers_logic.dart';
import 'package:arr_client/features/home/library_suggestions.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

final _at = DateTime(2026, 11, 26, 12);

ItemRef _ref(String instance, MediaKind kind, int id) =>
    ItemRef(instanceId: instance, kind: kind, remoteId: id);

Movie _movie(
  String instance,
  int id,
  String title, {
  int? year,
  Duration? runtime,
  bool hasFile = true,
  int size = 0,
}) => Movie(
  ref: _ref(instance, MediaKind.movie, id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
  year: year,
  runtime: runtime,
  hasFile: hasFile,
  sizeOnDisk: size,
);

Series _series(
  String instance,
  int id,
  String title, {
  Duration? runtime,
  int files = 0,
  int? seasons,
  List<Season> seasonList = const [],
  int size = 0,
}) => Series(
  ref: _ref(instance, MediaKind.series, id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
  runtime: runtime,
  episodeFileCount: files,
  seasonCount: seasons,
  seasons: seasonList,
  sizeOnDisk: size,
);

Artist _artist(String instance, int id, String title, int albums) => Artist(
  ref: _ref(instance, MediaKind.artist, id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
  albumCount: albums,
  sizeOnDisk: 5,
);

Author _author(String instance, int id, String title, int books) => Author(
  ref: _ref(instance, MediaKind.author, id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
  totalBookCount: books,
  sizeOnDisk: 5,
);

Movie _titled(
  String instance,
  int id,
  String title,
  String sort, {
  int year = 1950,
}) => Movie(
  ref: _ref(instance, MediaKind.movie, id),
  title: title,
  sortTitle: sort,
  monitored: true,
  state: ItemState.downloaded,
  year: year,
);

ServiceAnswer<SavedItem> _answer(String id, List<LibraryItem> items) =>
    ServiceAnswer(
      instanceId: id,
      name: 'Name $id',
      loading: false,
      value: [for (final item in items) (item: item, readAt: _at)],
    );

Map<NumberKind, int> _counts(LibraryNumbers numbers) => {
  for (final tile in numbers.tiles) tile.kind: tile.count,
};

void main() {
  group('counts', () {
    test('count each kind and leave out a kind the profile does not have', () {
      final numbers = libraryNumbers([
        _answer('a', [_movie('a', 1, 'One'), _movie('a', 2, 'Two')]),
        _answer('b', [_series('b', 1, 'Show')]),
      ], 1);

      expect(_counts(numbers), {NumberKind.movies: 2, NumberKind.shows: 1});
      expect(numbers.tiles.map((tile) => tile.kind), [
        NumberKind.movies,
        NumberKind.shows,
      ]);
    });

    test(
      'count albums of artists and books of authors like the statistics',
      () {
        final numbers = libraryNumbers([
          _answer('m', [_artist('m', 1, 'Band', 3), _artist('m', 2, 'Duo', 4)]),
          _answer('r', [_author('r', 1, 'Writer', 6)]),
        ], 1);

        expect(_counts(numbers), {NumberKind.albums: 7, NumberKind.books: 6});
      },
    );

    test('a single service shows only its kind', () {
      final numbers = libraryNumbers([
        _answer('a', [_movie('a', 1, 'One')]),
      ], 1);

      expect(numbers.tiles, hasLength(1));
      expect(numbers.tiles.single.instanceId, 'a');
      expect(numbers.tiles.single.instanceName, 'Name a');
      expect(numbers.tiles.single.services, 1);
    });

    test('equal counts open the lower instance id, whatever the order', () {
      for (final order in [
        ['a', 'b'],
        ['b', 'a'],
      ]) {
        final numbers = libraryNumbers([
          for (final id in order) _answer(id, [_movie(id, 1, 'One')]),
        ], 1);

        expect(numbers.tiles.single.instanceId, 'a');
        expect(numbers.tiles.single.count, 2);
      }
    });

    test('add services of one kind and open the one with the most', () {
      final numbers = libraryNumbers([
        _answer('a', [_movie('a', 1, 'One')]),
        _answer('b', [_movie('b', 1, 'Two'), _movie('b', 2, 'Three')]),
      ], 1);

      final tile = numbers.tiles.single;
      expect(tile.count, 3);
      expect(tile.services, 2);
      expect(tile.instanceId, 'b');
    });

    test('have nothing before a read, for an empty or an unread library', () {
      expect(libraryNumbers(null, 1).tiles, isEmpty);
      expect(libraryNumbers(const [], 1).tiles, isEmpty);
      expect(libraryNumbers([_answer('a', const [])], 1).tiles, isEmpty);
      expect(
        libraryNumbers(const [
          ServiceAnswer<SavedItem>(
            instanceId: 'a',
            name: 'a',
            loading: false,
            failure: Unreachable(),
          ),
        ], 1).tiles,
        isEmpty,
      );
    });

    test('count nothing for an artist without albums', () {
      expect(
        libraryNumbers([
          _answer('a', [_artist('a', 1, 'Band', 0)]),
        ], 1).tiles,
        isEmpty,
      );
    });
  });

  group('time to watch', () {
    test('sums films with a file and episodes with a file', () {
      final numbers = libraryNumbers([
        _answer('a', [
          _movie('a', 1, 'One', runtime: const Duration(minutes: 100)),
          _movie('a', 2, 'Two', runtime: const Duration(minutes: 80)),
          _series(
            'a',
            3,
            'Show',
            runtime: const Duration(minutes: 30),
            files: 10,
          ),
        ]),
      ], 1);

      expect(numbers.watchTime, const Duration(minutes: 480));
      expect(numbers.watchAtLeast, isFalse);
    });

    test('does not count a film without a file or a show without episodes', () {
      final numbers = libraryNumbers([
        _answer('a', [
          _movie(
            'a',
            1,
            'Wanted',
            runtime: const Duration(hours: 2),
            hasFile: false,
          ),
          _series('a', 2, 'Empty', runtime: const Duration(minutes: 40)),
          _movie('a', 3, 'Have', runtime: const Duration(minutes: 90)),
        ]),
      ], 1);

      expect(numbers.watchTime, const Duration(minutes: 90));
      expect(numbers.watchAtLeast, isFalse);
    });

    test('says at least when a title on disk has no runtime', () {
      final numbers = libraryNumbers([
        _answer('a', [
          _movie('a', 1, 'Known', runtime: const Duration(minutes: 90)),
          _movie('a', 2, 'Unknown'),
        ]),
        _answer('b', [
          _series('b', 1, 'Zero', runtime: Duration.zero, files: 4),
        ]),
      ], 1);

      expect(numbers.watchTime, const Duration(minutes: 90));
      expect(numbers.watchAtLeast, isTrue);
    });

    test('says at least for a show whose runtime is zero', () {
      final numbers = libraryNumbers([
        _answer('a', [
          _movie('a', 1, 'Known', runtime: const Duration(minutes: 90)),
          _series('a', 2, 'Zero', runtime: Duration.zero, files: 4),
        ]),
      ], 1);

      expect(numbers.watchTime, const Duration(minutes: 90));
      expect(numbers.watchAtLeast, isTrue);
    });

    test(
      'a show without episodes and no runtime does not make it at least',
      () {
        final numbers = libraryNumbers([
          _answer('a', [
            _movie('a', 1, 'Known', runtime: const Duration(minutes: 90)),
            _series('a', 2, 'Empty'),
          ]),
        ], 1);

        expect(numbers.watchTime, const Duration(minutes: 90));
        expect(numbers.watchAtLeast, isFalse);
      },
    );

    test('a film with a file and a zero runtime says at least', () {
      final numbers = libraryNumbers([
        _answer('a', [
          _movie('a', 1, 'Known', runtime: const Duration(minutes: 90)),
          _movie('a', 2, 'Zero', runtime: Duration.zero),
        ]),
      ], 1);

      expect(numbers.watchTime, const Duration(minutes: 90));
      expect(numbers.watchAtLeast, isTrue);
    });

    test('has no figure when no title has a runtime', () {
      final numbers = libraryNumbers([
        _answer('a', [
          _movie('a', 1, 'Unknown'),
          _series('a', 2, 'S', files: 3),
        ]),
      ], 1);

      expect(numbers.watchTime, isNull);
      expect(numbers.tiles, hasLength(2));
    });
  });

  group('size on disk', () {
    test('is the sum when every service reports it', () {
      final numbers = libraryNumbers([
        _answer('a', [_movie('a', 1, 'One', size: 1000)]),
        _answer('b', [_series('b', 1, 'Show', size: 2000)]),
        _answer('c', [_artist('c', 1, 'Band', 2)]),
      ], 1);

      expect(numbers.sizeOnDisk, 3005);
    });

    test('is not shown when a service reports none', () {
      final numbers = libraryNumbers([
        _answer('a', [_movie('a', 1, 'One', size: 1000)]),
        _answer('b', [_series('b', 1, 'Show')]),
      ], 1);

      expect(numbers.sizeOnDisk, isNull);
    });

    test('is not shown when a service is still loading or failed', () {
      for (final other in [
        const ServiceAnswer<SavedItem>(
          instanceId: 'b',
          name: 'b',
          loading: true,
        ),
        const ServiceAnswer<SavedItem>(
          instanceId: 'b',
          name: 'b',
          loading: false,
          failure: Unreachable(),
        ),
        _answer('b', const []),
      ]) {
        final numbers = libraryNumbers([
          _answer('a', [_movie('a', 1, 'One', size: 1000)]),
          other,
        ], 1);

        expect(numbers.sizeOnDisk, isNull);
        expect(_counts(numbers), {NumberKind.movies: 1});
      }
    });
  });

  group('fun fact', () {
    final answers = [
      _answer('a', [
        _movie('a', 1, 'Metropolis', year: 1927),
        _movie('a', 2, 'Newer', year: 2001),
        _series('a', 3, 'Long Show', seasons: 14),
        _series('a', 4, 'Short Show', seasons: 2),
        _artist('a', 5, 'Band', 9),
        _author('a', 6, 'Writer', 12),
      ]),
    ];

    NumbersFact? fact(int seed) => libraryNumbers(answers, seed).fact;

    test('names the longest series, oldest film, artist and author', () {
      final seen = {
        for (var seed = 0; seed < 4; seed++) fact(seed)!.kind: fact(seed)!,
      };

      expect(seen.keys.toSet(), FactKind.values.toSet());
      expect(seen[FactKind.longestSeries]!.title, 'Long Show');
      expect(seen[FactKind.longestSeries]!.value, 14);
      expect(seen[FactKind.oldestFilm]!.title, 'Metropolis');
      expect(seen[FactKind.oldestFilm]!.value, 1927);
      expect(seen[FactKind.mostAlbums]!.title, 'Band');
      expect(seen[FactKind.mostBooks]!.title, 'Writer');
    });

    test('is the same on the same day, whatever the order of the answers', () {
      final reversed = [
        _answer('a', [
          for (final saved in answers.single.value!.reversed) saved.item,
        ]),
      ];

      for (var seed = 20600; seed < 20610; seed++) {
        expect(libraryNumbers(reversed, seed).fact, fact(seed));
        expect(fact(seed), fact(seed));
      }
    });

    test('is another fact on the next day', () {
      for (var seed = 20600; seed < 20610; seed++) {
        expect(fact(seed)!.kind, isNot(fact(seed + 1)!.kind));
      }
    });

    test('takes the first title by name when two tie', () {
      final tied = libraryNumbers([
        _answer('a', [
          _movie('a', 1, 'Zed', year: 1950),
          _movie('a', 2, 'Abel', year: 1950),
        ]),
      ], 0);

      expect(tied.fact!.title, 'Abel');
    });

    test('a series of two seasons and an artist of two albums qualify', () {
      final series = libraryNumbers([
        _answer('a', [_series('a', 1, 'Two', seasons: 2)]),
      ], 0).fact;
      final artist = libraryNumbers([
        _answer('a', [_artist('a', 1, 'Duo', 2)]),
      ], 0).fact;
      final author = libraryNumbers([
        _answer('a', [_author('a', 1, 'Pair', 2)]),
      ], 0).fact;

      expect(series, (kind: FactKind.longestSeries, title: 'Two', value: 2));
      expect(artist, (kind: FactKind.mostAlbums, title: 'Duo', value: 2));
      expect(author, (kind: FactKind.mostBooks, title: 'Pair', value: 2));
    });

    test('a year of zero is not the oldest film', () {
      final fact = libraryNumbers([
        _answer('a', [
          _movie('a', 1, 'Unknown Year', year: 0),
          _movie('a', 2, 'Real', year: 1950),
        ]),
      ], 0).fact;

      expect(fact, (kind: FactKind.oldestFilm, title: 'Real', value: 1950));
    });

    test('specials are not a season', () {
      final specials = [
        const Season(number: 0, monitored: true),
        const Season(number: 1, monitored: true),
      ];
      final plain = libraryNumbers([
        _answer('a', [_series('a', 1, 'Show', seasonList: specials)]),
      ], 0);
      final counted = libraryNumbers([
        _answer('a', [
          _series(
            'a',
            1,
            'Show',
            seasonList: [...specials, const Season(number: 2, monitored: true)],
          ),
        ]),
      ], 0).fact;

      expect(plain.fact, isNull);
      expect(counted, (kind: FactKind.longestSeries, title: 'Show', value: 2));
    });

    test('the author with the most books wins, not the fewest', () {
      final fact = libraryNumbers([
        _answer('a', [
          _author('a', 1, 'Few', 3),
          _author('a', 2, 'Many', 12),
          _author('a', 3, 'Some', 5),
        ]),
      ], 0).fact;

      expect(fact, (kind: FactKind.mostBooks, title: 'Many', value: 12));
    });

    test('a tie on the sort title goes to the lower instance, whatever '
        'the order', () {
      for (final order in [
        ['a', 'b'],
        ['b', 'a'],
      ]) {
        final fact = libraryNumbers([
          for (final id in order)
            _answer(id, [_titled(id, 1, 'From $id', 'same')]),
        ], 0).fact;

        expect(fact!.title, 'From a');
      }
    });

    test('a tie on sort title and instance goes to the lower id', () {
      for (final order in [
        [1, 2],
        [2, 1],
      ]) {
        final fact = libraryNumbers([
          _answer('a', [
            for (final id in order) _titled('a', id, 'Id $id', 'same'),
          ]),
        ], 0).fact;

        expect(fact!.title, 'Id 1');
      }
    });

    test('has none when the data has nothing to say', () {
      final plain = libraryNumbers([
        _answer('a', [
          _movie('a', 1, 'No Year'),
          _series('a', 2, 'One Season', seasons: 1),
          _artist('a', 3, 'Single', 1),
        ]),
      ], 5);

      expect(plain.tiles, isNotEmpty);
      expect(plain.fact, isNull);
    });
  });
}
