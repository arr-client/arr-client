library;

import 'package:arr_client/features/search/search_hit.dart';
import 'package:arr_client/features/search/search_sort.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

SearchHit _found(
  String name, {
  int? year,
  DateTime? released,
  double? rating,
  int id = 1,
}) => SearchHit.fromDiscovery(
  'wishes',
  DiscoveryTitle(
    tmdbId: id,
    mediaType: DiscoveryMediaType.movie,
    title: name,
    year: year,
    releaseDate: released,
    rating: rating,
    availability: Availability.unknown,
    availability4k: Availability.unknown,
  ),
);

SearchHit _looked(
  String name, {
  int? year,
  double? rating,
  int? scale,
  int id = 1,
}) => SearchHit.fromLookup(
  'films',
  AddCandidate(
    kind: MediaKind.movie,
    title: name,
    year: year,
    externalIds: ExternalIds(tmdbId: id),
    facts: CandidateFacts(rating: rating, ratingScale: scale),
  ),
);

List<String> _names(List<SearchHit> hits) => [
  for (final hit in hits) hit.title,
];

void main() {
  group('Sorting search results', () {
    final hits = [
      _found('A', released: DateTime.utc(1995, 12, 15), rating: 8.3),
      _found('B', rating: 8),
      _found('C', released: DateTime.utc(2021, 10, 22), rating: 8),
      _found('D', released: DateTime.utc(1998, 6, 1), rating: 7),
      _found('E', released: DateTime.utc(1998, 6, 1)),
      _found('F', year: 1990, rating: 9),
    ];

    test('Best match keeps the order the services gave', () {
      expect(_names(sortedHits(hits, SearchSort.bestMatch)), _names(hits));
    });

    test('Newest puts the latest first and no date last', () {
      expect(_names(sortedHits(hits, SearchSort.newest)), [
        'C',
        'D',
        'E',
        'A',
        'F',
        'B',
      ]);
    });

    test('Highest rated puts the best first and no rating last', () {
      expect(_names(sortedHits(hits, SearchSort.highestRated)), [
        'F',
        'A',
        'B',
        'C',
        'D',
        'E',
      ]);
    });

    test('ties keep the order of the services for Newest', () {
      final tied = [
        _found('X', released: DateTime.utc(2000), id: 1),
        _found('Y', released: DateTime.utc(2000), id: 2),
        _found('Z', released: DateTime.utc(2000), id: 3),
      ];
      expect(_names(sortedHits(tied, SearchSort.newest)), ['X', 'Y', 'Z']);
      expect(_names(sortedHits(tied.reversed.toList(), SearchSort.newest)), [
        'Z',
        'Y',
        'X',
      ]);
    });

    test('ties keep the order of the services for Highest rated', () {
      final tied = [
        for (final (index, name) in ['X', 'Y', 'Z', 'W', 'V'].indexed)
          _found(name, rating: 6.5, id: index),
      ];
      expect(_names(sortedHits(tied, SearchSort.highestRated)), [
        'X',
        'Y',
        'Z',
        'W',
        'V',
      ]);
    });

    test('titles with no date or rating at all keep their order, last', () {
      final bare = [
        _found('N1', id: 1),
        _found('N2', id: 2),
        _found('S', rating: 5, year: 2001, id: 3),
        _found('N3', id: 4),
      ];
      expect(_names(sortedHits(bare, SearchSort.newest)), [
        'S',
        'N1',
        'N2',
        'N3',
      ]);
      expect(_names(sortedHits(bare, SearchSort.highestRated)), [
        'S',
        'N1',
        'N2',
        'N3',
      ]);
    });

    test('does not change the list it was given', () {
      final before = _names(hits);
      sortedHits(hits, SearchSort.newest);
      sortedHits(hits, SearchSort.highestRated);
      expect(_names(hits), before);
    });

    test('an empty list and one title come back as they are', () {
      expect(sortedHits(const [], SearchSort.newest), isEmpty);
      final one = [_found('A', rating: 1)];
      expect(_names(sortedHits(one, SearchSort.highestRated)), ['A']);
    });
  });

  group('The release of a hit', () {
    test('is its release date', () {
      expect(
        searchReleaseOf(_found('A', released: DateTime.utc(2000, 3, 4))),
        DateTime.utc(2000, 3, 4),
      );
    });

    test('is its release date before its year', () {
      expect(
        searchReleaseOf(
          _found('A', year: 1990, released: DateTime.utc(2000, 3, 4)),
        ),
        DateTime.utc(2000, 3, 4),
      );
    });

    test('falls back to its year', () {
      expect(searchReleaseOf(_found('A', year: 1990)), DateTime.utc(1990));
      expect(searchReleaseOf(_looked('A', year: 1985)), DateTime.utc(1985));
    });

    test('is unknown with neither', () {
      expect(searchReleaseOf(_found('A')), isNull);
    });

    test('a full date beats a year of the same title in the order', () {
      final hits = [
        _found('Year', year: 2001, id: 1),
        _found('Date', released: DateTime.utc(2001, 6, 1), id: 2),
      ];
      expect(_names(sortedHits(hits, SearchSort.newest)), ['Date', 'Year']);
    });
  });

  group('The rating of a hit', () {
    test('is the rating of the requests service', () {
      expect(searchRatingOf(_found('A', rating: 7.5)), 7.5);
    });

    test('is unknown when it is zero or absent', () {
      expect(searchRatingOf(_found('A', rating: 0)), isNull);
      expect(searchRatingOf(_found('A')), isNull);
      expect(searchRatingOf(_looked('A', rating: 0)), isNull);
    });

    test('of a library is put on the scale of ten', () {
      expect(searchRatingOf(_looked('A', rating: 4, scale: 5)), 8);
      expect(searchRatingOf(_looked('A', rating: 7.2)), closeTo(7.2, 0.0001));
      expect(searchRatingOf(_looked('A', rating: 72)), closeTo(7.2, 0.0001));
    });

    test('of a library and a service are not mixed up', () {
      final both = _looked(
        'A',
        rating: 4,
        scale: 5,
        id: 3,
      ).mergedWith(_found('A', rating: 6, id: 3));
      expect(searchRatingOf(both), 6);
    });

    test('orders a five star title against a ten point one', () {
      final hits = [
        _found('Ten', rating: 7, id: 1),
        _looked('Five', rating: 4.5, scale: 5, id: 2),
      ];
      expect(_names(sortedHits(hits, SearchSort.highestRated)), [
        'Five',
        'Ten',
      ]);
    });
  });

  group('The names of the sorts', () {
    test('are found by name and not otherwise', () {
      for (final sort in SearchSort.values) {
        expect(SearchSort.named(sort.name), sort);
      }
      expect(SearchSort.named('oldest'), isNull);
      expect(SearchSort.named(null), isNull);
    });
  });
}
