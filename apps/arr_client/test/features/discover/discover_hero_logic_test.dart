library;

import 'package:arr_client/features/discover/discover_hero_logic.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'tab_support.dart';

DiscoveryTitle _title(
  int id, {
  String? backdrop = 'back',
  Availability availability = Availability.unknown,
  RequestStatus? requestStatus,
  bool active = false,
}) => entry(
  id,
  'Title $id',
  backdrop: backdrop,
  availability: availability,
  requestStatus: requestStatus,
  hasActiveRequest: active,
);

List<DiscoveryTitle> _plain(int count) => [
  for (var id = 1; id <= count; id++) _title(id),
];

int _id(DiscoveryTitle? title) => title!.tmdbId;

void main() {
  group('who may lead', () {
    test('a plain title with a backdrop may', () {
      expect(heroEligible(_title(1)), isTrue);
    });

    test('a title with no backdrop may not', () {
      expect(heroEligible(_title(1, backdrop: null)), isFalse);
    });

    for (final held in [
      Availability.available,
      Availability.partial,
      Availability.pending,
      Availability.processing,
    ]) {
      test('a title that is ${held.name} may not', () {
        expect(heroEligible(_title(1, availability: held)), isFalse);
      });
    }

    for (final barred in [Availability.blocklisted, Availability.deleted]) {
      test('a title that is ${barred.name} may not', () {
        expect(heroEligible(_title(1, availability: barred)), isFalse);
      });
    }

    for (final status in [RequestStatus.pending, RequestStatus.approved]) {
      test('a title with a ${status.name} request may not', () {
        expect(heroEligible(_title(1, requestStatus: status)), isFalse);
      });
    }

    test('a title with an active request may not', () {
      expect(heroEligible(_title(1, active: true)), isFalse);
    });

    test('a declined request does not stop a title leading', () {
      expect(
        heroEligible(_title(1, requestStatus: RequestStatus.declined)),
        isTrue,
      );
    });

    test('only the first five who may lead are in the pool', () {
      final titles = [
        _title(1, availability: Availability.available),
        for (var id = 2; id <= 12; id++) _title(id),
      ];

      expect(
        [for (final t in heroCandidates(titles)) t.tmdbId],
        [2, 3, 4, 5, 6],
      );
    });

    test('no day ever picks from beyond the pool', () {
      final titles = _plain(12);
      for (var day = 0; day < 60; day++) {
        final pick = heroPick(
          titles,
          now: DateTime(2026, 12, 1).add(Duration(days: day)),
          step: 0,
        );
        expect(_id(pick), lessThanOrEqualTo(5));
      }
    });
  });

  group('the pick', () {
    test('nothing when no title may lead', () {
      expect(
        heroPick(
          [_title(1, backdrop: null), _title(2, active: true)],
          now: DateTime(2026, 12, 28, 9),
          step: 0,
        ),
        isNull,
      );
      expect(heroPick(const [], now: DateTime(2026, 12, 28), step: 0), isNull);
    });

    test('is the same all day long', () {
      final titles = _plain(5);
      final morning = heroPick(
        titles,
        now: DateTime(2026, 12, 28, 0, 5),
        step: 0,
      );
      for (final hour in [3, 9, 12, 18, 23]) {
        expect(
          heroPick(titles, now: DateTime(2026, 12, 28, hour, 59), step: 0),
          same(morning),
        );
      }
    });

    test('is the same for a clock held in UTC or in local time', () {
      final titles = _plain(5);
      final local = DateTime(2026, 12, 28, 20, 30);
      expect(
        heroPick(titles, now: local.toUtc(), step: 0),
        same(heroPick(titles, now: local, step: 0)),
      );
    });

    test('is another title on another day', () {
      final titles = _plain(5);
      final seen = {
        for (var day = 0; day < 5; day++)
          _id(
            heroPick(
              titles,
              now: DateTime(2026, 12, 28).add(Duration(days: day)),
              step: 0,
            ),
          ),
      };
      expect(seen, hasLength(5));
    });

    test('the next day is the next title of the pool', () {
      final titles = _plain(5);
      final today = _id(heroPick(titles, now: DateTime(2026, 12, 28), step: 0));
      final tomorrow = _id(
        heroPick(titles, now: DateTime(2026, 12, 29), step: 0),
      );
      expect(tomorrow, today % 5 + 1);
    });

    test('a pull to refresh steps to the next title of the pool', () {
      final titles = _plain(5);
      final now = DateTime(2026, 12, 28, 10);
      final first = _id(heroPick(titles, now: now, step: 0));
      expect(_id(heroPick(titles, now: now, step: 1)), first % 5 + 1);
      expect(_id(heroPick(titles, now: now, step: 5)), first);
    });

    test('a single title that may lead is always the pick', () {
      final titles = [
        _title(1, availability: Availability.available),
        _title(2),
        _title(3, backdrop: null),
      ];
      for (var step = 0; step < 4; step++) {
        expect(
          _id(heroPick(titles, now: DateTime(2026, 12, 28), step: step)),
          2,
        );
      }
    });
  });

  group('keeping the title shown', () {
    final now = DateTime(2026, 12, 28, 10);

    test('stays on the kept title although it is now requested', () {
      final titles = [
        _title(1),
        _title(2, requestStatus: RequestStatus.pending),
        _title(3),
      ];
      expect(
        _id(heroTitle(titles, kept: heroKeyOf(titles[1]), now: now, step: 0)),
        2,
      );
    });

    test('picks again when the kept title is no longer in the list', () {
      final titles = _plain(3);
      final answer = heroTitle(
        titles,
        kept: (DiscoveryMediaType.series, 99),
        now: now,
        step: 0,
      );
      expect(answer, same(heroPick(titles, now: now, step: 0)));
    });

    test('picks again when the kept title lost its backdrop', () {
      final titles = [_title(1, backdrop: null), _title(2)];
      expect(
        _id(heroTitle(titles, kept: heroKeyOf(titles[0]), now: now, step: 0)),
        2,
      );
    });

    test('a kept title is told apart by kind as well as number', () {
      final film = entry(
        7,
        'Film',
        type: DiscoveryMediaType.movie,
        backdrop: 'back',
      );
      final show = entry(
        7,
        'Show',
        type: DiscoveryMediaType.series,
        backdrop: 'back',
      );
      expect(
        heroTitle([film, show], kept: heroKeyOf(show), now: now, step: 0),
        same(show),
      );
      expect(
        heroTitle([show, film], kept: heroKeyOf(film), now: now, step: 0),
        same(film),
      );
    });
  });

  group('what the button asks', () {
    test('a plain title asks Request when requests can be made', () {
      expect(
        heroAsk(_title(1), canRequest: true, stale: false),
        HeroAsk.request,
      );
    });

    test('a plain title asks Open when requests cannot be made', () {
      expect(heroAsk(_title(1), canRequest: false, stale: false), HeroAsk.open);
    });

    test('an old read never offers Request', () {
      expect(heroAsk(_title(1), canRequest: true, stale: true), HeroAsk.open);
    });

    test('a requested title says Requested', () {
      expect(
        heroAsk(
          _title(1, requestStatus: RequestStatus.pending),
          canRequest: true,
          stale: false,
        ),
        HeroAsk.requested,
      );
      expect(
        heroAsk(
          _title(1, availability: Availability.processing),
          canRequest: true,
          stale: true,
        ),
        HeroAsk.requested,
      );
    });

    for (final held in [Availability.available, Availability.partial]) {
      test('a ${held.name} title asks Open', () {
        expect(
          heroAsk(
            _title(1, availability: held),
            canRequest: true,
            stale: false,
          ),
          HeroAsk.open,
        );
      });
    }

    test('only an available title holds the hero back from Save', () {
      expect(
        heroHolds(_title(1, availability: Availability.available)),
        isTrue,
      );
      expect(heroHolds(_title(1, availability: Availability.partial)), isFalse);
      expect(heroHolds(_title(1)), isFalse);
    });
  });
}
