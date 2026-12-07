library;

import 'package:arr_client/features/library/library_entry.dart';
import 'package:arr_client/features/library/library_query.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/adapters/library_ordering.dart';

import '../../app/fake_library.dart';

class _Real extends FakeLibrary implements LibraryOrdering {
  _Real() : super(itemKind: MediaKind.artist);

  @override
  List<String> get sortFields => lidarrSortFields;

  @override
  List<String> get quickFilters => lidarrQuickFilters;

  @override
  List<String> get facetFields => lidarrFacetFields;

  @override
  LibraryFact? fact(String field, LibraryItem item, LibraryNames names) =>
      lidarrFact(field, item, names);

  @override
  bool matches(String filter, LibraryItem item) => lidarrMatches(filter, item);

  @override
  Set<String> facet(String field, LibraryItem item) => lidarrFacet(field, item);
}

final _ordering = _Real();

Artist _artist(
  String title, {
  DateTime? next,
  int albums = 1,
  int files = 0,
  int tracks = 0,
  bool monitored = true,
  SeriesStatus status = SeriesStatus.continuing,
  String? path,
}) => Artist(
  ref: ItemRef(
    instanceId: 'a',
    kind: MediaKind.artist,
    remoteId: title.hashCode,
  ),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: monitored,
  state: ItemState.downloaded,
  status: status,
  nextAlbum: next,
  albumCount: albums,
  trackFileCount: files,
  trackCount: tracks,
  path: path,
);

List<String> _sorted(
  List<Artist> artists,
  String field, {
  bool ascending = true,
}) => [
  for (final entry in sortEntries([
    for (final artist in artists) LibraryEntry(artist, ordering: _ordering),
  ], LibrarySort(field: field, ascending: ascending)))
    entry.item.title,
];

void main() {
  final artists = [
    _artist('Delta'),
    _artist(
      'Bravo',
      next: DateTime.utc(2027, 3, 1),
      albums: 4,
      files: 9,
      tracks: 10,
    ),
    _artist(
      'Charlie',
      next: DateTime.utc(2027, 1, 1),
      albums: 2,
      files: 1,
      tracks: 10,
    ),
    _artist(
      'Alpha',
      next: DateTime.utc(2027, 1, 1),
      albums: 2,
      files: 5,
      tracks: 10,
    ),
  ];

  test('the next album is sorted by its real date, ties by title', () {
    expect(_sorted(artists, 'nextAlbum'), [
      'Alpha',
      'Charlie',
      'Bravo',
      'Delta',
    ]);
  });

  test(
    'reversing the direction reverses the dates but keeps ties by title',
    () {
      expect(_sorted(artists, 'nextAlbum', ascending: false), [
        'Bravo',
        'Alpha',
        'Charlie',
        'Delta',
      ]);
    },
  );

  test('an artist with no next album is last in either direction', () {
    for (final ascending in [true, false]) {
      expect(
        _sorted(artists, 'nextAlbum', ascending: ascending).last,
        'Delta',
        reason: '$ascending',
      );
    }
  });

  test('albums and track progress sort by their counts', () {
    expect(_sorted(artists, 'albums'), ['Delta', 'Alpha', 'Charlie', 'Bravo']);
    expect(_sorted(artists, 'albums', ascending: false), [
      'Bravo',
      'Alpha',
      'Charlie',
      'Delta',
    ]);
    expect(_sorted(artists, 'trackProgress', ascending: false), [
      'Delta',
      'Bravo',
      'Alpha',
      'Charlie',
    ]);
  });

  test('an artist with no path is last, the rest by path', () {
    final withPaths = [
      _artist('Delta'),
      _artist('Bravo', path: '/music/a'),
      _artist('Alpha', path: '/music/b'),
    ];

    expect(_sorted(withPaths, 'path'), ['Bravo', 'Alpha', 'Delta']);
    expect(_sorted(withPaths, 'path', ascending: false), [
      'Alpha',
      'Bravo',
      'Delta',
    ]);
  });

  test('a first tap on the next album shows the soonest album first', () {
    expect(LibrarySortField.nextAlbum.ascendingFirst, isTrue);
    expect(LibrarySortField.lastAlbum.ascendingFirst, isFalse);
  });

  group('a stored key the service no longer offers', () {
    final offered = LibrarySortField.offered(_ordering);

    test('year is not offered for artists', () {
      expect(offered, isNot(contains(LibrarySortField.year)));
    });

    test('falls back to the title, which the menu then shows', () {
      expect(LibrarySortField.resolve('year', offered), LibrarySortField.title);
      expect(
        LibrarySortField.resolve('nextAiring', offered),
        LibrarySortField.title,
      );
      expect(
        LibrarySortField.resolve('albums', offered),
        LibrarySortField.albums,
      );
    });

    test('sorts by the title it falls back to', () {
      final entries = [
        for (final artist in artists) LibraryEntry(artist, ordering: _ordering),
      ];

      expect(
        [
          for (final entry in sortEntries(
            entries,
            const LibrarySort(field: 'year'),
            offered: offered,
          ))
            entry.item.title,
        ],
        ['Alpha', 'Bravo', 'Charlie', 'Delta'],
      );
    });
  });
}
