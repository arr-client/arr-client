library;

import 'package:arr_client/features/discover/discover_facet_tiles.dart';
import 'package:arr_client/features/discover/discover_rails_data.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'tab_support.dart';

void main() {
  group('what a poster says about its title', () {
    test('available is available', () {
      expect(
        standingOf(entry(1, 'A', availability: Availability.available)),
        TitleStanding.available,
      );
    });

    test('partial is partly available, never available', () {
      expect(
        standingOf(entry(1, 'A', availability: Availability.partial)),
        TitleStanding.partly,
      );
    });

    test('a pending or processing title is requested', () {
      for (final availability in [
        Availability.pending,
        Availability.processing,
      ]) {
        expect(
          standingOf(entry(1, 'A', availability: availability)),
          TitleStanding.requested,
        );
      }
    });

    test('a pending or approved request is requested', () {
      for (final status in [RequestStatus.pending, RequestStatus.approved]) {
        expect(
          standingOf(entry(1, 'A', requestStatus: status)),
          TitleStanding.requested,
        );
      }
    });

    test('a declined, failed or unknown request says nothing', () {
      for (final status in [
        RequestStatus.declined,
        RequestStatus.failed,
        RequestStatus.unknown,
        null,
      ]) {
        expect(standingOf(entry(1, 'A', requestStatus: status)), isNull);
      }
    });

    test('a blocklisted or deleted title says nothing', () {
      for (final availability in [
        Availability.blocklisted,
        Availability.deleted,
        Availability.unknown,
      ]) {
        expect(standingOf(entry(1, 'A', availability: availability)), isNull);
      }
    });

    test('available wins over a request that is still listed', () {
      expect(
        standingOf(
          entry(
            1,
            'A',
            availability: Availability.available,
            requestStatus: RequestStatus.approved,
          ),
        ),
        TitleStanding.available,
      );
    });
  });

  group('when a rail is stamped', () {
    final read = DateTime(2026, 12, 24, 12);
    final titles = [entry(1, 'A')];

    test('a fresh read has no stamp', () {
      expect(
        DiscoverRail(
          titles: titles,
          readAt: read,
        ).staleSince(read.add(const Duration(minutes: 14))),
        isNull,
      );
    });

    test('an old read is stamped with when it was read', () {
      expect(
        DiscoverRail(
          titles: titles,
          readAt: read,
        ).staleSince(read.add(const Duration(minutes: 16))),
        read,
      );
    });

    test('a later failed read keeps the posters and is stamped', () {
      final rail = DiscoverRail(
        titles: titles,
        readAt: read,
      ).failed(const Unreachable());

      expect(rail.titles, titles);
      expect(rail.staleSince(read), read);
    });

    test('a rail never read has no stamp and is unread', () {
      const rail = DiscoverRail(failure: Unreachable());

      expect(rail.staleSince(read), isNull);
      expect(rail.unread, isTrue);
    });

    test('reading again keeps what was read', () {
      final rail = DiscoverRail(titles: titles, readAt: read).loading();

      expect(rail.titles, titles);
      expect(rail.reading, isTrue);
    });
  });

  group('the genre tiles', () {
    test('every colour carries white text at 4.5 to 1 or better', () {
      for (final color in facetTileColors) {
        final ratio = 1.05 / (color.computeLuminance() + 0.05);
        expect(ratio, greaterThanOrEqualTo(4.5), reason: '$color');
      }
    });
  });
}
