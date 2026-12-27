library;

import 'package:arr_client/features/search/search_hit.dart';
import 'package:arr_client/features/search/search_layout.dart';
import 'package:arr_client/features/search/search_standing.dart';
import 'package:arr_client/features/search/search_wall.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

const _held = ItemRef(instanceId: 'films', kind: MediaKind.movie, remoteId: 5);

SearchHit _lookup({bool held = false, bool addable = true}) =>
    SearchHit.fromLookup(
      'films',
      AddCandidate(
        kind: MediaKind.movie,
        title: 'Alien',
        externalIds: const ExternalIds(tmdbId: 1),
        existingRefs: [if (held) _held],
        sourceByInstance: {
          if (addable) 'films': const {'tmdbId': 1},
        },
      ),
    );

DiscoveryTitle _found({
  Availability availability = Availability.unknown,
  Availability availability4k = Availability.unknown,
  RequestStatus? status,
  RequestStatus? status4k,
  bool active = false,
}) => DiscoveryTitle(
  tmdbId: 1,
  mediaType: DiscoveryMediaType.movie,
  title: 'Alien',
  availability: availability,
  availability4k: availability4k,
  requestStatus: status,
  requestStatus4k: status4k,
  hasActiveRequest: active,
);

SearchHit _seerr(DiscoveryTitle title) =>
    SearchHit.fromDiscovery('wishes', title);

SearchHit _both(DiscoveryTitle title, {bool held = false}) =>
    _lookup(held: held).mergedWith(_seerr(title));

void main() {
  group('the standing of a hit', () {
    test('a held title is in the library whatever else is known', () {
      expect(searchStandingOf(_lookup(held: true)), SearchStanding.inLibrary);
      expect(
        searchStandingOf(
          _both(_found(availability: Availability.available), held: true),
        ),
        SearchStanding.inLibrary,
      );
    });

    test('an available title says so in either quality', () {
      expect(
        searchStandingOf(_seerr(_found(availability: Availability.available))),
        SearchStanding.available,
      );
      expect(
        searchStandingOf(
          _seerr(_found(availability4k: Availability.available)),
        ),
        SearchStanding.available,
      );
    });

    test('a partly available title says so in either quality', () {
      expect(
        searchStandingOf(_seerr(_found(availability: Availability.partial))),
        SearchStanding.partlyAvailable,
      );
      expect(
        searchStandingOf(_seerr(_found(availability4k: Availability.partial))),
        SearchStanding.partlyAvailable,
      );
    });

    test('available beats partly available, which beats requested', () {
      expect(
        searchStandingOf(
          _seerr(
            _found(
              availability: Availability.partial,
              availability4k: Availability.available,
            ),
          ),
        ),
        SearchStanding.available,
      );
      expect(
        searchStandingOf(
          _seerr(
            _found(
              availability: Availability.pending,
              availability4k: Availability.partial,
            ),
          ),
        ),
        SearchStanding.partlyAvailable,
      );
    });

    test('a pending or processing title is requested', () {
      for (final availability in [
        Availability.pending,
        Availability.processing,
      ]) {
        expect(
          searchStandingOf(_seerr(_found(availability: availability))),
          SearchStanding.requested,
        );
        expect(
          searchStandingOf(_seerr(_found(availability4k: availability))),
          SearchStanding.requested,
        );
      }
    });

    test('a pending or approved request makes a title requested', () {
      for (final status in [RequestStatus.pending, RequestStatus.approved]) {
        expect(
          searchStandingOf(_seerr(_found(status: status))),
          SearchStanding.requested,
        );
        expect(
          searchStandingOf(_seerr(_found(status4k: status))),
          SearchStanding.requested,
        );
      }
      expect(
        searchStandingOf(_seerr(_found(active: true))),
        SearchStanding.requested,
      );
    });

    test('a declined, failed or completed request is not a pending one', () {
      for (final status in [
        RequestStatus.declined,
        RequestStatus.failed,
        RequestStatus.completed,
        RequestStatus.unknown,
      ]) {
        expect(
          searchStandingOf(_seerr(_found(status: status))),
          SearchStanding.request,
        );
        expect(
          searchStandingOf(_seerr(_found(status4k: status))),
          SearchStanding.request,
        );
      }
    });

    test('a requested title that a service can add is still requested', () {
      expect(
        searchStandingOf(_both(_found(availability: Availability.pending))),
        SearchStanding.requested,
      );
    });

    test('a title a service can add is Add, one only a request service knows '
        'is Request', () {
      expect(searchStandingOf(_lookup()), SearchStanding.add);
      expect(searchStandingOf(_both(_found())), SearchStanding.add);
      expect(searchStandingOf(_seerr(_found())), SearchStanding.request);
    });

    test('a title nobody can add or request has no standing', () {
      expect(searchStandingOf(_lookup(addable: false)), isNull);
    });

    test('a blocklisted or deleted title is not requested', () {
      for (final availability in [
        Availability.blocklisted,
        Availability.deleted,
      ]) {
        expect(
          searchStandingOf(_seerr(_found(availability: availability))),
          SearchStanding.request,
        );
      }
    });

    test('only the library and available count as held', () {
      expect(
        {
          for (final standing in SearchStanding.values)
            if (standing.held) standing,
        },
        {SearchStanding.inLibrary, SearchStanding.available},
      );
    });
  });

  group('the filter', () {
    final hits = [
      _lookup(held: true),
      _seerr(_found(availability: Availability.available)),
      _seerr(_found(availability: Availability.partial)),
      _seerr(_found(availability: Availability.pending)),
      _lookup(),
      _seerr(_found()),
      _lookup(addable: false),
    ];

    List<int> picked(SearchFilter filter) => [
      for (final (at, hit) in hits.indexed)
        if (filter.admits(hit)) at,
    ];

    test('All keeps every hit', () {
      expect(picked(SearchFilter.all), [0, 1, 2, 3, 4, 5, 6]);
    });

    test('Not in your library keeps what is not held, with no standing', () {
      expect(picked(SearchFilter.notInLibrary), [2, 3, 4, 5, 6]);
    });

    test('In your library keeps what is held or available', () {
      expect(picked(SearchFilter.inLibrary), [0, 1]);
    });

    test('the two filters split the hits and keep their order', () {
      final not = filteredHits(hits, SearchFilter.notInLibrary);
      final held = filteredHits(hits, SearchFilter.inLibrary);
      expect(not.length + held.length, hits.length);
      expect(identical(not.first, hits[2]), isTrue);
      expect(identical(not.last, hits[6]), isTrue);
      expect(filteredHits(hits, SearchFilter.all), same(hits));
    });
  });

  group('the layout', () {
    test('is the poster wall from 600 dp, the list below', () {
      expect(searchLayoutFor(null, 599.9), LibraryLayout.list);
      expect(searchLayoutFor(null, 600), LibraryLayout.grid);
      expect(searchLayoutFor(null, 840), LibraryLayout.grid);
      expect(searchLayoutFor(null, 320), LibraryLayout.list);
    });

    test('is what was chosen at any width', () {
      expect(searchLayoutFor(LibraryLayout.list, 840), LibraryLayout.list);
      expect(searchLayoutFor(LibraryLayout.grid, 320), LibraryLayout.grid);
    });
  });

  group('the shape of the wall', () {
    SearchWallShape shape(double width, [double scale = 1]) => searchWallShape(
      available: width - 2 * (width < 600 ? 16 : 24),
      screenWidth: width,
      textScale: scale,
    );

    test('has two columns on a small phone', () {
      final one = shape(320);
      expect(one.columns, 2);
      expect(one.poster, closeTo(140, 0.01));
    });

    test('has more columns on a wider screen', () {
      expect(shape(360).columns, 3);
      expect(shape(400).columns, 3);
      expect(shape(600).columns, 4);
      expect(shape(840).columns, 5);
      expect(shape(1200).columns, 8);
    });

    test('has at most two columns at 200% text and more', () {
      for (final scale in [2.0, 2.5, 3.0]) {
        expect(shape(840, scale).columns, 2, reason: '$scale');
        expect(shape(400, scale).columns, 2, reason: '$scale');
        expect(shape(320, scale).columns, 2, reason: '$scale');
      }
      expect(shape(840, 1.99).columns, 5);
    });

    test('has one column when two posters do not fit', () {
      final one = searchWallShape(
        available: 150,
        screenWidth: 200,
        textScale: 3,
      );
      expect(one.columns, 1);
      expect(one.poster, 150);
    });

    test('never grows a poster past one and a half times its width', () {
      final one = searchWallShape(
        available: 288,
        screenWidth: 320,
        textScale: 3,
      );
      expect(one.poster, lessThanOrEqualTo(104 * 1.5));
      final wide = searchWallShape(
        available: 1000,
        screenWidth: 700,
        textScale: 3,
      );
      expect(wide.poster, 128 * 1.5);
    });

    test('keeps the posters inside the width', () {
      for (final width in [320.0, 360.0, 400.0, 600.0, 840.0, 1200.0]) {
        final one = shape(width);
        final margin = width < 600 ? 16 : 24;
        expect(
          one.columns * one.poster + (one.columns - 1) * 8,
          lessThanOrEqualTo(width - 2 * margin + 0.01),
          reason: '$width',
        );
      }
    });
  });
}
