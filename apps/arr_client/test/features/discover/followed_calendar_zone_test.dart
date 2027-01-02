@TestOn('linux || mac-os')
library;

import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:arr_client/features/discover/followed_people_data.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../calendar/device_zone.dart';
import 'tab_support.dart';

const _zones = ['UTC', 'Pacific/Kiritimati', 'America/Los_Angeles'];

const _ana = FollowedPerson(id: 1, name: 'Ana Lee');

DiscoveryTitle _title(int id, DateTime date) => DiscoveryTitle(
  tmdbId: id,
  mediaType: DiscoveryMediaType.movie,
  title: 'Title $id',
  releaseDate: date,
  availability: Availability.unknown,
  availability4k: Availability.unknown,
);

DateTime _day(DateTime moment, [int plus = 0]) =>
    DateTime(moment.year, moment.month, moment.day + plus);

void main() {
  tearDown(() => setDeviceZone(startZone));

  for (final zone in _zones) {
    test('in $zone a release today is out and one tomorrow is coming', () {
      setDeviceZone(zone);
      final now = DateTime.utc(2026, 12, 24, 23, 30).toLocal();
      final today = _title(1, _day(now));
      final tomorrow = _title(2, _day(now, 1));
      final yesterday = _title(3, _day(now, -1));
      final tonight = _title(4, DateTime(now.year, now.month, now.day, 23, 59));
      final small = _title(5, DateTime(now.year, now.month, now.day + 1, 0, 1));

      expect(releasesAfter(today, now), isFalse);
      expect(releasesAfter(tomorrow, now), isTrue);
      expect(releasesAfter(yesterday, now), isFalse);
      expect(releasesAfter(tonight, now), isFalse);
      expect(releasesAfter(small, now), isTrue);
      final picks = followedPicks([
        (_ana, [yesterday, today, tomorrow]),
      ], now: now);
      expect([for (final pick in picks) pick.title.tmdbId], [2, 1, 3]);
    });

    testWidgets('in $zone the rail puts a release tomorrow before one today', (
      tester,
    ) async {
      setDeviceZone(zone);
      final now = DateTime.utc(2026, 12, 24, 23, 30).toLocal();
      final home = await TabHarness.start(
        tester,
        size: const Size(400, 1400),
        seed: (seerr) {
          seerr.credits[1] = [
            entry(11, 'Today Film', year: 2026, releaseDate: _day(now)),
            entry(12, 'Tomorrow Film', year: 2026, releaseDate: _day(now, 1)),
          ];
        },
      );
      final profile = await home.app.activeProfile;
      await home.app.services.preferences.saveFollowedPeople(profile, [
        const FollowedPerson(id: 1, name: 'Ana Lee'),
      ]);
      await home.pump(tester, now: now);

      final titles = [
        for (final card in tester.widgetList<PosterCard>(
          find.descendant(
            of: find.ancestor(
              of: find.text('From people you follow', skipOffstage: false),
              matching: find.byType(PosterRail, skipOffstage: false),
            ),
            matching: find.byType(PosterCard, skipOffstage: false),
          ),
        ))
          card.title,
      ];
      expect(titles, ['Tomorrow Film', 'Today Film']);
      expect(find.byType(DiscoverBrowse), findsOneWidget);
      await home.stop(tester);
    });
  }
}
