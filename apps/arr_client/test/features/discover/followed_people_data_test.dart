import 'package:arr_client/features/discover/followed_people_data.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 12, 24, 12);

const _ana = FollowedPerson(id: 1, name: 'Ana Lee');

const _bo = FollowedPerson(id: 2, name: 'Bo Chen');

DiscoveryTitle _title(
  int id,
  DateTime? date, {
  DiscoveryMediaType type = DiscoveryMediaType.movie,
}) => DiscoveryTitle(
  tmdbId: id,
  mediaType: type,
  title: 'Title $id',
  releaseDate: date,
  availability: Availability.unknown,
  availability4k: Availability.unknown,
);

List<int> _ids(List<FollowedPick> picks) => [
  for (final pick in picks) pick.title.tmdbId,
];

void main() {
  group('the order', () {
    test('puts what is coming first, soonest first, then the newest', () {
      final picks = followedPicks([
        (
          _ana,
          [
            _title(1, DateTime(2020)),
            _title(2, DateTime(2027, 9)),
            _title(3, DateTime(2026, 6)),
            _title(4, DateTime(2027, 3)),
          ],
        ),
      ], now: _now);

      expect(_ids(picks), [4, 2, 3, 1]);
    });

    test('counts a release today as out and one tomorrow as coming', () {
      final picks = followedPicks([
        (
          _ana,
          [
            _title(1, DateTime(2026, 12, 24)),
            _title(2, DateTime(2026, 12, 25)),
            _title(3, DateTime(2026, 12, 23)),
          ],
        ),
      ], now: _now);

      expect(_ids(picks), [2, 1, 3]);
      expect(releasesAfter(picks.first.title, _now), isTrue);
      expect(releasesAfter(picks[1].title, _now), isFalse);
    });

    test('keeps the order it was given for the same day', () {
      final picks = followedPicks([
        (_ana, [_title(5, DateTime(2026, 5)), _title(6, DateTime(2026, 5))]),
        (_bo, [_title(7, DateTime(2026, 5))]),
      ], now: _now);

      expect(_ids(picks), [5, 6, 7]);
    });

    test('keeps the order it was given across more than thirty-two titles', () {
      final day = DateTime(2026, 5);
      final picks = followedPicks(
        [
          (_ana, [for (var n = 1; n <= 40; n++) _title(n, day)]),
          (_bo, [for (var n = 41; n <= 70; n++) _title(n, day)]),
        ],
        now: _now,
        cap: 100,
      );

      expect(_ids(picks), [for (var n = 1; n <= 70; n++) n]);
    });

    test('keeps the order of coming titles of the same day too', () {
      final day = DateTime(2027, 5);
      final picks = followedPicks(
        [
          (_ana, [for (var n = 1; n <= 40; n++) _title(n, day)]),
          (_bo, [for (var n = 41; n <= 70; n++) _title(n, day)]),
        ],
        now: _now,
        cap: 100,
      );

      expect(_ids(picks), [for (var n = 1; n <= 70; n++) n]);
    });

    test('leaves out a credit with no release date', () {
      final picks = followedPicks([
        (_ana, [_title(1, null), _title(2, DateTime(2026, 5))]),
      ], now: _now);

      expect(_ids(picks), [2]);
    });
  });

  group('sharing', () {
    test('lists a title two people share once, with both of them', () {
      final picks = followedPicks([
        (_ana, [_title(1, DateTime(2027, 3)), _title(2, DateTime(2026, 5))]),
        (_bo, [_title(1, DateTime(2027, 3))]),
      ], now: _now);

      expect(_ids(picks), [1, 2]);
      expect([for (final person in picks.first.people) person.id], [1, 2]);
      expect(picks.last.people.single.id, 1);
    });

    test('counts one person once however often the credit is listed', () {
      final picks = followedPicks([
        (_ana, [_title(1, DateTime(2027, 3)), _title(1, DateTime(2027, 3))]),
      ], now: _now);

      expect(picks.single.people, hasLength(1));
    });

    test('tells a film from a show with the same id', () {
      final picks = followedPicks([
        (_ana, [_title(1, DateTime(2027, 3))]),
        (_bo, [_title(1, DateTime(2027, 3), type: DiscoveryMediaType.series)]),
      ], now: _now);

      expect(picks, hasLength(2));
      expect(picks.every((pick) => pick.people.length == 1), isTrue);
    });
  });

  group('the cap', () {
    test('holds twenty at most, keeping the first in order', () {
      final picks = followedPicks([
        (_ana, [for (var n = 1; n <= 30; n++) _title(n, DateTime(2026, 1, n))]),
      ], now: _now);

      expect(picks, hasLength(20));
      expect(followedRailCap, 20);
      expect(picks.first.title.tmdbId, 30);
      expect(picks.last.title.tmdbId, 11);
    });

    test('cuts the shared titles with the rest', () {
      final picks = followedPicks(
        [
          (
            _ana,
            [for (var n = 1; n <= 5; n++) _title(n, DateTime(2026, 1, n))],
          ),
          (_bo, [for (var n = 1; n <= 5; n++) _title(n, DateTime(2026, 1, n))]),
        ],
        now: _now,
        cap: 3,
      );

      expect(_ids(picks), [5, 4, 3]);
      expect(picks.every((pick) => pick.people.length == 2), isTrue);
    });
  });

  test('is empty when nothing was read', () {
    expect(followedPicks(const [], now: _now), isEmpty);
    expect(followedPicks([(_ana, const [])], now: _now), isEmpty);
  });
}
