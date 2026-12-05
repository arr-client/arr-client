/// Which days a month and a week show, and the numbers of a day. In zones east
/// and west of UTC, where a day is not what 24 hours from UTC midnight gives.
@TestOn('linux || mac-os')
library;

import 'package:arr_client/features/calendar/calendar_range.dart';
import 'package:arr_client/features/calendar/day_stats.dart';
import 'package:arr_client/src/l10n/generated/app_localizations_en.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'device_zone.dart';

const _sunday = 0;
const _monday = 1;

/// The dates, as (year, month, day), of the days from up to, but not including,
/// to, counted as dates.
List<(int, int, int)> _dates(({DateTime from, DateTime to}) range) {
  final days = <(int, int, int)>[];
  for (var d = range.from; d.isBefore(range.to);) {
    days.add((d.year, d.month, d.day));
    d = DateTime(d.year, d.month, d.day + 1);
  }
  return days;
}

CalendarEvent _event(ItemState state) => CalendarEvent(
  itemRef: const ItemRef(instanceId: 'a', kind: MediaKind.episode, remoteId: 1),
  title: 'Episode',
  date: DateTime(2026, 11, 26),
  dateKind: CalendarDateKind.airDate,
  state: state,
);

void main() {
  tearDown(() => setDeviceZone(startZone));

  group('the grid of a month', () {
    for (final (name, month, first, from, to, length) in [
      // A month of 30 days that starts on a Sunday: a first row without days of
      // the month before.
      (
        'starting on the first day',
        DateTime(2026, 11),
        _sunday,
        DateTime(2026, 11),
        DateTime(2026, 12, 6),
        35,
      ),
      // The same month where the week starts on Monday.
      (
        'starting a day after the first',
        DateTime(2026, 11),
        _monday,
        DateTime(2026, 10, 26),
        DateTime(2026, 12, 7),
        42,
      ),
      // 28 days from a Monday to a Sunday: exactly four weeks.
      (
        'of 28 days in four weeks',
        DateTime(2027, 2),
        _monday,
        DateTime(2027, 2),
        DateTime(2027, 3),
        28,
      ),
      (
        'of 28 days in five weeks',
        DateTime(2027, 2),
        _sunday,
        DateTime(2027, 1, 31),
        DateTime(2027, 3, 7),
        35,
      ),
      (
        'of 30 days',
        DateTime(2026, 4),
        _sunday,
        DateTime(2026, 3, 29),
        DateTime(2026, 5, 3),
        35,
      ),
      // 31 days that run into a sixth week.
      (
        'of 31 days in six weeks',
        DateTime(2026, 8),
        _sunday,
        DateTime(2026, 7, 26),
        DateTime(2026, 9, 6),
        42,
      ),
      (
        'across a year',
        DateTime(2026, 12),
        _monday,
        DateTime(2026, 11, 30),
        DateTime(2027, 1, 4),
        35,
      ),
    ]) {
      test(name, () {
        final range = monthGridRange(month, first);
        expect(range.from, from);
        expect(range.to, to);
        expect(_dates(range), hasLength(length));
        expect(length % 7, 0);
      });
    }

    // Local midnights counted as dates, where the clocks change within the
    // month and where the zone is a day away from UTC.
    for (final zone in [
      'America/New_York',
      'Pacific/Auckland',
      'Pacific/Pago_Pago',
      'Pacific/Kiritimati',
      'Australia/Lord_Howe',
    ]) {
      test('keeps whole days in $zone', () {
        setDeviceZone(zone);
        for (final month in [
          DateTime(2026, 3),
          DateTime(2026, 4),
          DateTime(2026, 10),
          DateTime(2026, 11),
        ]) {
          final range = monthGridRange(month, _sunday);
          expect(range.from.hour, 0, reason: '$month');
          expect(range.to.hour, 0, reason: '$month');
          expect(range.from.weekday, DateTime.sunday);
          expect(range.to.weekday, DateTime.sunday);
          // A change of the clocks makes a week 167 or 169 hours.
          expect(_dates(range).length % 7, 0);
        }
      });
    }
  });

  // The integration test asks the server for these windows, worked out there
  // with the same function: here they are given as dates, so that a fault in
  // it cannot make both agree. The server's request adds a day either side.
  group('the window asked of the server for December 2026', () {
    test('with weeks that start on Sunday', () {
      final range = monthGridRange(DateTime(2026, 12), _sunday);
      expect(range.from, DateTime(2026, 11, 29));
      expect(range.to, DateTime(2027, 1, 3));
      expect(range.from.subtract(const Duration(days: 1)).day, 28);
      expect(range.to.add(const Duration(days: 1)), DateTime(2027, 1, 4));
    });

    test('with weeks that start on Monday', () {
      final range = monthGridRange(DateTime(2026, 12), _monday);
      expect(range.from, DateTime(2026, 11, 30));
      expect(range.to, DateTime(2027, 1, 4));
      expect(range.to.add(const Duration(days: 1)), DateTime(2027, 1, 5));
    });
  });

  group('the days of a week', () {
    test('start on the first day of the week', () {
      final sunday = weekRange(DateTime(2026, 11, 26), _sunday);
      expect(sunday.from, DateTime(2026, 11, 22));
      expect(sunday.to, DateTime(2026, 11, 29));
      final monday = weekRange(DateTime(2026, 11, 26), _monday);
      expect(monday.from, DateTime(2026, 11, 23));
      expect(monday.to, DateTime(2026, 11, 30));
      // The first day itself, and the last.
      expect(
        weekRange(DateTime(2026, 11, 22), _sunday).from,
        DateTime(2026, 11, 22),
      );
      expect(
        weekRange(DateTime(2026, 11, 28), _sunday).to,
        DateTime(2026, 11, 29),
      );
    });

    test('are seven dates over a change of the clocks', () {
      setDeviceZone('America/New_York');
      // The clocks go back on 1 November 2026.
      final week = weekRange(DateTime(2026, 11, 1), _sunday);
      expect(week.from, DateTime(2026, 11));
      expect(week.to, DateTime(2026, 11, 8));
      final before = weekRange(DateTime(2026, 10, 28), _sunday);
      expect(before.to, DateTime(2026, 11));
      expect(before.to.difference(before.from).inHours, 168);
      expect(week.to.difference(week.from).inHours, 169);
      expect(_dates(before), hasLength(7));
      // And forwards, in March.
      final spring = weekRange(DateTime(2026, 3, 8), _sunday);
      expect(spring.to.difference(spring.from).inHours, 167);
      expect(_dates(spring), hasLength(7));
    });

    test('are seven dates a day away from UTC in either direction', () {
      for (final zone in ['Pacific/Pago_Pago', 'Pacific/Kiritimati']) {
        setDeviceZone(zone);
        final week = weekRange(DateTime(2026, 11, 26), _sunday);
        expect(week.from, DateTime(2026, 11, 22), reason: zone);
        expect(week.to.hour, 0);
        expect(_dates(week), hasLength(7));
      }
    });
  });

  group('the numbers of a day', () {
    final strings = AppLocalizationsEn();

    test('count releases by state', () {
      final stats = DayStats.of([
        _event(ItemState.downloaded),
        _event(ItemState.downloaded),
        _event(ItemState.missing),
        _event(ItemState.needsAttention),
        _event(ItemState.downloading),
        _event(ItemState.unreleased),
        _event(ItemState.unmonitored),
      ]);
      expect(stats.total, 7);
      expect(stats.downloaded, 2);
      expect(
        stats.describe(strings),
        '7 releases, 2 missing, 1 downloading, 2 downloaded, '
        '1 not yet released, 1 other',
      );
    });

    test('name only what there is', () {
      expect(DayStats.empty.describe(strings), 'no releases');
      expect(
        DayStats.of([_event(ItemState.downloaded)]).describe(strings),
        '1 release, 1 downloaded',
      );
    });

    test('add up over a range of days', () {
      final byDay = {
        DateTime(2026, 11, 25): DayStats.of([_event(ItemState.missing)]),
        DateTime(2026, 11, 26): DayStats.of([
          _event(ItemState.downloaded),
          _event(ItemState.missing),
        ]),
        DateTime(2026, 12): DayStats.of([_event(ItemState.missing)]),
      };
      final sum = statsOfRange(
        byDay,
        DateTime(2026, 11, 26),
        DateTime(2026, 12),
      );
      expect(sum.total, 2);
      expect(sum.downloaded, 1);
    });
  });
}
