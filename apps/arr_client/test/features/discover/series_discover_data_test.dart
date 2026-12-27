library;

import 'package:arr_client/features/discover/series_discover_data.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

Series _show(
  int id,
  String name, {
  SeriesStatus status = SeriesStatus.unknown,
  DateTime? added,
  DateTime? next,
  DateTime? last,
  List<String> genres = const [],
  String? network,
}) => Series(
  ref: ItemRef(instanceId: 'a', kind: MediaKind.series, remoteId: id),
  title: name,
  sortTitle: name.toLowerCase(),
  monitored: true,
  state: ItemState.downloaded,
  addedAt: added,
  status: status,
  nextAiring: next,
  lastAired: last,
  genres: genres,
  network: network,
);

List<String> _names(Iterable<Series> series) => [
  for (final item in series) item.title,
];

final _now = DateTime.utc(2026, 12, 24, 12);

void main() {
  group('recentlyAdded', () {
    test('lists the newest first and leaves out series with no date', () {
      final shown = recentlyAdded([
        _show(1, 'Old', added: DateTime.utc(2020)),
        _show(2, 'Undated'),
        _show(3, 'New', added: DateTime.utc(2026)),
      ]);

      expect(_names(shown), ['New', 'Old']);
    });

    test('breaks a tie by title', () {
      final day = DateTime.utc(2026, 3, 3);
      final shown = recentlyAdded([
        _show(1, 'Beta', added: day),
        _show(2, 'Alpha', added: day),
      ]);

      expect(_names(shown), ['Alpha', 'Beta']);
    });

    test('keeps only the limit', () {
      final shown = recentlyAdded([
        for (var n = 0; n < 5; n++)
          _show(n, 'S$n', added: DateTime.utc(2026, 1, n + 1)),
      ], limit: 2);

      expect(_names(shown), ['S4', 'S3']);
    });
  });

  group('returningSoon', () {
    test('keeps continuing series with a future air date, soonest first', () {
      final shown = returningSoon([
        _show(
          1,
          'Later',
          status: SeriesStatus.continuing,
          next: DateTime.utc(2027, 2),
        ),
        _show(
          2,
          'Sooner',
          status: SeriesStatus.continuing,
          next: DateTime.utc(2026, 12, 30),
        ),
        _show(
          3,
          'Past',
          status: SeriesStatus.continuing,
          next: DateTime.utc(2026, 12, 1),
        ),
        _show(
          4,
          'Ended',
          status: SeriesStatus.ended,
          next: DateTime.utc(2027, 1),
        ),
        _show(5, 'No date', status: SeriesStatus.continuing),
      ], _now);

      expect(_names(shown), ['Sooner', 'Later']);
    });

    test('keeps a series airing at this very moment', () {
      final shown = returningSoon([
        _show(1, 'Now', status: SeriesStatus.continuing, next: _now),
      ], _now);

      expect(_names(shown), ['Now']);
    });

    test('keeps only the limit', () {
      final shown = returningSoon(
        [
          for (var n = 0; n < 4; n++)
            _show(
              n,
              'S$n',
              status: SeriesStatus.continuing,
              next: DateTime.utc(2027, 1, n + 1),
            ),
        ],
        _now,
        limit: 3,
      );

      expect(_names(shown), ['S0', 'S1', 'S2']);
    });
  });

  group('endedSeries', () {
    test('keeps ended series, latest finale first', () {
      final shown = endedSeries([
        _show(1, 'Early', status: SeriesStatus.ended, last: DateTime.utc(2010)),
        _show(2, 'Late', status: SeriesStatus.ended, last: DateTime.utc(2024)),
        _show(3, 'Running', status: SeriesStatus.continuing),
      ]);

      expect(_names(shown), ['Late', 'Early']);
    });

    test('keeps only the limit', () {
      final shown = endedSeries([
        for (var n = 0; n < 4; n++)
          _show(
            n,
            'S$n',
            status: SeriesStatus.ended,
            last: DateTime.utc(2000 + n),
          ),
      ], limit: 1);

      expect(_names(shown), ['S3']);
    });
  });

  group('facets', () {
    final library = [
      _show(1, 'A', genres: ['Drama', 'Crime'], network: 'HBO'),
      _show(2, 'B', genres: ['drama', ' Drama '], network: 'hbo'),
      _show(3, 'C', genres: ['Comedy', ''], network: 'BBC'),
      _show(4, 'D'),
    ];

    test('count each series once per genre, most first, ignoring case', () {
      final genres = facetsOf(library, SeriesFacetKind.genre);

      expect(genres, [
        (name: 'Drama', count: 2),
        (name: 'Comedy', count: 1),
        (name: 'Crime', count: 1),
      ]);
    });

    test('count networks the same way and skip series with none', () {
      final networks = facetsOf(library, SeriesFacetKind.network);

      expect(networks, [(name: 'HBO', count: 2), (name: 'BBC', count: 1)]);
    });

    test('find the series of one genre by title, ignoring case', () {
      expect(_names(seriesOfFacet(library, SeriesFacetKind.genre, 'DRAMA')), [
        'A',
        'B',
      ]);
      expect(
        _names(seriesOfFacet(library, SeriesFacetKind.genre, 'None')),
        isEmpty,
      );
    });

    test('find the series of one network and not of a genre by that name', () {
      expect(_names(seriesOfFacet(library, SeriesFacetKind.network, 'bbc')), [
        'C',
      ]);
      expect(
        _names(seriesOfFacet(library, SeriesFacetKind.genre, 'bbc')),
        isEmpty,
      );
    });
  });
}
