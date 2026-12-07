library;

import 'package:arr_client/features/library/library_entry.dart';
import 'package:arr_client/features/library/library_query.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

Series _series(
  String title, {
  int id = 1,
  int? year,
  List<String> alternates = const [],
  SeriesIds ids = const SeriesIds(),
}) => Series(
  ref: ItemRef(instanceId: 'x', kind: MediaKind.series, remoteId: id),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: true,
  state: ItemState.downloaded,
  year: year,
  ids: ids,
  alternateTitles: [
    for (final alternate in alternates) AlternateTitle(title: alternate),
  ],
);

Movie _movie(
  String title, {
  int id = 1,
  List<String> alternates = const [],
  MovieIds ids = const MovieIds(),
}) => Movie(
  ref: ItemRef(instanceId: 'x', kind: MediaKind.movie, remoteId: id),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: true,
  state: ItemState.downloaded,
  ids: ids,
  alternateTitles: [
    for (final alternate in alternates) AlternateTitle(title: alternate),
  ],
);

List<String> _found(List<LibraryItem> items, String text) => [
  for (final entry in filterEntries(
    [for (final item in items) LibraryEntry(item)],
    LibraryFilters(text: text),
    {'x'},
  ))
    entry.item.title,
];

void main() {
  final shows = [
    _series(
      'Attack on Titan',
      id: 1,
      year: 2013,
      alternates: ['Shingeki no Kyojin', 'L’Attaque des Titans'],
      ids: const SeriesIds(tvdb: 267440, tmdb: 1429, imdb: 'tt2560140'),
    ),
    _series(
      'Breaking Bad',
      id: 2,
      year: 2008,
      alternates: ['Braking Bad'],
      ids: const SeriesIds(tvdb: 81189, tmdb: 1396, imdb: 'tt0903747'),
    ),
    _series('Plain', id: 3),
  ];

  group('the search text on a series', () {
    test('finds the title, in any case and by part', () {
      expect(_found(shows, 'BREAKING'), ['Breaking Bad']);
      expect(_found(shows, 'tack on'), ['Attack on Titan']);
    });

    test('finds an alternate title', () {
      expect(_found(shows, 'shingeki'), ['Attack on Titan']);
      expect(_found(shows, 'braking'), ['Breaking Bad']);
      expect(_found(shows, 'attaque'), ['Attack on Titan']);
    });

    test('finds the TVDB, TMDB and IMDb ids exactly', () {
      expect(_found(shows, '267440'), ['Attack on Titan']);
      expect(_found(shows, '1396'), ['Breaking Bad']);
      expect(_found(shows, 'tt0903747'), ['Breaking Bad']);
      expect(_found(shows, 'TT2560140'), ['Attack on Titan']);
    });

    test('does not find a part of an id', () {
      expect(_found(shows, '2674'), isEmpty);
      expect(_found(shows, 'tt0903'), isEmpty);
    });

    test('finds a year from three digits, never from one or two', () {
      expect(_found(shows, '2013'), ['Attack on Titan']);
      expect(_found(shows, '200'), ['Breaking Bad']);
      expect(_found(shows, '20'), isEmpty);
    });

    test('a title with none of these is found by its title only', () {
      expect(_found(shows, 'plain'), ['Plain']);
      expect(_found(shows, 'nothing'), isEmpty);
    });
  });

  group('the search text on a movie', () {
    final films = [
      _movie(
        'Spirited Away',
        id: 1,
        alternates: ['Sen to Chihiro no Kamikakushi'],
        ids: const MovieIds(tmdb: 129, imdb: 'tt0245429'),
      ),
      _movie('Heat', id: 2, ids: const MovieIds(tmdb: 949)),
    ];

    test('finds an alternate title and the ids', () {
      expect(_found(films, 'chihiro'), ['Spirited Away']);
      expect(_found(films, '949'), ['Heat']);
      expect(_found(films, 'tt0245429'), ['Spirited Away']);
    });
  });
}
