library;

import 'package:arr_client/features/discover/discover_requests_data.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'tab_support.dart' show askedFor;

MediaRequest request(
  int id, {
  int? tmdb,
  DiscoveryMediaType type = DiscoveryMediaType.movie,
  RequestStatus status = RequestStatus.pending,
  Availability availability = Availability.unknown,
  DateTime? created,
}) => askedFor(
  id,
  tmdb: tmdb,
  type: type,
  status: status,
  availability: availability,
  created: created,
);

List<int> ids(List<MediaRequest> list) => [for (final r in list) r.id];

void main() {
  group('standing of a request', () {
    RequestStanding? standing(
      RequestStatus status,
      Availability availability,
    ) => requestStandingOf(
      request(1, status: status, availability: availability),
    );

    test('pending waits for approval whatever else is said', () {
      expect(
        standing(RequestStatus.pending, Availability.unknown),
        RequestStanding.waiting,
      );
      expect(
        standing(RequestStatus.pending, Availability.pending),
        RequestStanding.waiting,
      );
    });

    test('approved is being added until Seerr says available', () {
      expect(
        standing(RequestStatus.approved, Availability.unknown),
        RequestStanding.beingAdded,
      );
      expect(
        standing(RequestStatus.approved, Availability.processing),
        RequestStanding.beingAdded,
      );
      expect(
        standing(RequestStatus.approved, Availability.available),
        RequestStanding.ready,
      );
      expect(
        standing(RequestStatus.approved, Availability.partial),
        RequestStanding.partly,
      );
    });

    test('completed is ready only when the media is available', () {
      expect(
        standing(RequestStatus.completed, Availability.available),
        RequestStanding.ready,
      );
      expect(
        standing(RequestStatus.completed, Availability.partial),
        RequestStanding.partly,
      );
      expect(standing(RequestStatus.completed, Availability.unknown), isNull);
      expect(
        standing(RequestStatus.completed, Availability.processing),
        isNull,
      );
    });

    test('declined and failed are their own word even when available', () {
      expect(
        standing(RequestStatus.declined, Availability.available),
        RequestStanding.declined,
      );
      expect(
        standing(RequestStatus.failed, Availability.available),
        RequestStanding.failed,
      );
      expect(
        standing(RequestStatus.declined, Availability.unknown),
        RequestStanding.declined,
      );
      expect(
        standing(RequestStatus.failed, Availability.unknown),
        RequestStanding.failed,
      );
    });

    test('declined and failed outrank a removed or blocklisted title', () {
      expect(
        standing(RequestStatus.declined, Availability.deleted),
        RequestStanding.declined,
      );
      expect(
        standing(RequestStatus.failed, Availability.blocklisted),
        RequestStanding.failed,
      );
    });

    test('a removed or blocklisted title says so', () {
      expect(
        standing(RequestStatus.approved, Availability.deleted),
        RequestStanding.removed,
      );
      expect(
        standing(RequestStatus.pending, Availability.blocklisted),
        RequestStanding.blocklisted,
      );
    });

    test('an unknown request status follows the media status only', () {
      expect(
        standing(RequestStatus.unknown, Availability.available),
        RequestStanding.ready,
      );
      expect(
        standing(RequestStatus.unknown, Availability.partial),
        RequestStanding.partly,
      );
      expect(
        standing(RequestStatus.unknown, Availability.processing),
        RequestStanding.beingAdded,
      );
      expect(
        standing(RequestStatus.unknown, Availability.pending),
        RequestStanding.waiting,
      );
      expect(standing(RequestStatus.unknown, Availability.unknown), isNull);
    });

    test('only an available request counts as ready', () {
      for (final status in RequestStatus.values) {
        for (final availability in Availability.values) {
          final ready = isReadyRequest(
            request(1, status: status, availability: availability),
          );
          final expected =
              availability == Availability.available &&
              (status == RequestStatus.approved ||
                  status == RequestStatus.completed ||
                  status == RequestStatus.unknown);
          expect(ready, expected, reason: '$status $availability');
        }
      }
    });
  });

  group('your requests', () {
    final day = DateTime(2026, 12, 1);

    test('are newest first', () {
      final list = yourRequests([
        request(1, created: day),
        request(2, created: day.add(const Duration(days: 2))),
        request(3, created: day.add(const Duration(days: 1))),
      ]);
      expect(ids(list), [2, 3, 1]);
    });

    test('an undated request comes after dated ones, then by id', () {
      final list = yourRequests([
        request(5),
        request(1, created: day),
        request(7),
      ]);
      expect(ids(list), [1, 7, 5]);
    });

    test('a request of the same moment is ordered by id, newest first', () {
      final list = yourRequests([
        request(1, created: day),
        request(3, created: day),
        request(2, created: day),
      ]);
      expect(ids(list), [3, 2, 1]);
    });

    test('ready ones come first, each group newest first', () {
      final list = yourRequests([
        request(1, created: day.add(const Duration(days: 5))),
        request(
          2,
          status: RequestStatus.approved,
          availability: Availability.available,
          created: day,
        ),
        request(3, created: day.add(const Duration(days: 4))),
        request(
          4,
          status: RequestStatus.approved,
          availability: Availability.available,
          created: day.add(const Duration(days: 1)),
        ),
        request(
          5,
          status: RequestStatus.declined,
          created: day.add(const Duration(days: 6)),
        ),
      ]);
      expect(ids(list), [4, 2, 5, 1, 3]);
    });

    test('hold at most 20, taken from the newest', () {
      final list = yourRequests([
        for (var n = 1; n <= 30; n++)
          request(n, created: day.add(Duration(days: n))),
      ]);
      expect(list, hasLength(20));
      expect(ids(list).first, 30);
      expect(ids(list).last, 11);
    });

    test('an old ready request outside the newest 20 is not pulled in', () {
      final list = yourRequests([
        request(
          1,
          status: RequestStatus.approved,
          availability: Availability.available,
          created: day,
        ),
        for (var n = 2; n <= 21; n++)
          request(n, created: day.add(Duration(days: n))),
      ]);
      expect(list, hasLength(20));
      expect(ids(list), isNot(contains(1)));
    });

    test('a ready request inside the newest 20 jumps ahead', () {
      final list = yourRequests([
        for (var n = 2; n <= 21; n++)
          request(n, created: day.add(Duration(days: n))),
        request(
          1,
          status: RequestStatus.approved,
          availability: Availability.available,
          created: day.add(const Duration(days: 3)),
        ),
      ]);
      expect(list, hasLength(20));
      expect(ids(list).first, 1);
    });

    test('a title asked for twice is shown once, from its newest request', () {
      final list = yourRequests([
        request(1, tmdb: 7, created: day.add(const Duration(days: 2))),
        request(
          2,
          tmdb: 7,
          status: RequestStatus.approved,
          availability: Availability.available,
          created: day,
        ),
        request(3, tmdb: 8, created: day.add(const Duration(days: 1))),
      ]);
      expect(ids(list), [1, 3]);
    });

    test('a title asked for twice among more than 20 requests still leaves 20 '
        'titles', () {
      final list = yourRequests([
        for (var n = 1; n <= 21; n++)
          request(
            n,
            tmdb: 100 + n,
            created: day.add(Duration(days: n)),
          ),
        request(22, tmdb: 121, created: day.add(const Duration(days: 22))),
      ]);
      expect(list, hasLength(20));
      expect(ids(list).first, 22);
      expect(ids(list), isNot(contains(21)));
      expect(ids(list), contains(2));
    });

    test('the same id as a movie and as a series are two titles', () {
      final list = yourRequests([
        request(1, tmdb: 7, created: day),
        request(
          2,
          tmdb: 7,
          type: DiscoveryMediaType.series,
          created: day.add(const Duration(days: 1)),
        ),
      ]);
      expect(ids(list), [2, 1]);
    });

    test('none is none', () {
      expect(yourRequests(const []), isEmpty);
    });
  });
}
