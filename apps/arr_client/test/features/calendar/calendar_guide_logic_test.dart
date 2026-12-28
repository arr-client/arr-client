@TestOn('linux || mac-os')
library;

import 'package:arr_client/features/calendar/agenda_guide.dart';
import 'package:arr_client/features/calendar/merge.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'device_zone.dart';

DatedRelease _release(
  String title,
  DateTime date, {
  CalendarDateKind kind = CalendarDateKind.airDate,
}) {
  final event = CalendarEvent(
    itemRef: ItemRef(
      instanceId: 'i',
      kind: kind == CalendarDateKind.airDate
          ? MediaKind.episode
          : MediaKind.movie,
      remoteId: title.hashCode,
    ),
    title: title,
    date: date,
    dateKind: kind,
    state: ItemState.missing,
  );
  return (event: event, service: 'S', members: [event]);
}

CalendarEvent _event(DateTime date, {CalendarDateKind? kind}) =>
    _release('e', date, kind: kind ?? CalendarDateKind.airDate).event;

List<String> _titles(List<DatedRelease> releases) => [
  for (final release in releases) release.event.title,
];

const _zones = <String?>[
  null,
  'Pacific/Kiritimati',
  'America/Los_Angeles',
  'Pacific/Pago_Pago',
  'Asia/Kathmandu',
];

void main() {
  tearDown(() => setDeviceZone(startZone));

  group('which items have a time of day', () {
    test('only an air date carries one', () {
      for (final kind in CalendarDateKind.values) {
        expect(
          hasAirTime(_event(DateTime(2026, 11, 26, 20), kind: kind)),
          kind == CalendarDateKind.airDate,
          reason: '$kind',
        );
      }
    });
  });

  group('the guide of a day', () {
    final now = DateTime(2026, 11, 26, 21).toUtc();

    test('the item at the exact minute of now is next, not aired', () {
      final guide = guideDay([
        _release('before', now.subtract(const Duration(minutes: 1))),
        _release('exact', now),
        _release('after', now.add(const Duration(minutes: 1))),
      ], now);

      expect(_titles(guide.aired), ['before']);
      expect(_titles(guide.next), ['exact', 'after']);
      expect(guide.allDay, isEmpty);
    });

    test('items without a time are all day whatever the clock says', () {
      final guide = guideDay([
        _release(
          'film',
          DateTime(2026, 11, 26),
          kind: CalendarDateKind.digitalRelease,
        ),
        _release(
          'album',
          DateTime(2026, 11, 26, 23, 59),
          kind: CalendarDateKind.releaseDate,
        ),
        _release('episode', DateTime(2026, 11, 26, 8).toUtc()),
      ], now);

      expect(_titles(guide.allDay), ['film', 'album']);
      expect(_titles(guide.aired), ['episode']);
      expect(guide.next, isEmpty);
    });

    test('the order of each group is the order given', () {
      final guide = guideDay([
        _release('a', DateTime(2026, 11, 26, 9).toUtc()),
        _release('b', DateTime(2026, 11, 26, 10).toUtc()),
        _release('c', DateTime(2026, 11, 26, 22).toUtc()),
        _release('d', DateTime(2026, 11, 26, 23).toUtc()),
      ], now);

      expect(_titles(guide.aired), ['a', 'b']);
      expect(_titles(guide.next), ['c', 'd']);
    });

    test('now is the same moment in local or UTC form', () {
      final release = _release('exact', DateTime(2026, 11, 26, 21).toUtc());
      for (final form in [now.toUtc(), now.toLocal()]) {
        final guide = guideDay([release], form);
        expect(guide.next, hasLength(1));
        expect(guide.aired, isEmpty);
      }
    });

    for (final zone in _zones) {
      test('the split holds at midnight in ${zone ?? 'the default zone'}', () {
        setDeviceZone(zone);
        final midnight = DateTime(2026, 11, 26);
        final late = DateTime(2026, 11, 26, 23, 59).toUtc();
        final first = DateTime(2026, 11, 26, 0, 1).toUtc();

        final atStart = guideDay([_release('x', first)], midnight.toUtc());
        expect(atStart.next, hasLength(1));
        expect(atStart.aired, isEmpty);

        final atEnd = guideDay([_release('x', late)], DateTime(2026, 11, 27));
        expect(atEnd.aired, hasLength(1));
        expect(atEnd.next, isEmpty);
      });
    }

    test('the repeated hour of the clock change keeps both passes apart', () {
      setDeviceZone('America/Los_Angeles');
      final firstPass = DateTime.utc(2026, 11, 1, 8, 30);
      final secondPass = DateTime.utc(2026, 11, 1, 9, 30);
      expect(firstPass.toLocal().hour, secondPass.toLocal().hour);

      final guide = guideDay([
        _release('first', firstPass),
        _release('second', secondPass),
      ], DateTime.utc(2026, 11, 1, 9));

      expect(_titles(guide.aired), ['first']);
      expect(_titles(guide.next), ['second']);
    });

    test('the skipped hour of the clock change leaves no gap', () {
      setDeviceZone('America/Los_Angeles');
      final before = DateTime.utc(2026, 3, 8, 9, 59);
      final after = DateTime.utc(2026, 3, 8, 10, 1);
      final guide = guideDay([
        _release('before', before),
        _release('after', after),
      ], DateTime.utc(2026, 3, 8, 10));

      expect(_titles(guide.aired), ['before']);
      expect(_titles(guide.next), ['after']);
    });
  });

  group('tonight', () {
    for (final zone in _zones) {
      final name = zone ?? 'the default zone';

      test('runs from 17:00 to midnight in $name', () {
        setDeviceZone(zone);
        final day = DateTime(2026, 11, 26);
        bool at(DateTime local) => isTonight(_event(local.toUtc()), day);

        expect(at(DateTime(2026, 11, 26, 16, 59, 59, 999)), isFalse);
        expect(at(DateTime(2026, 11, 26, 17)), isTrue);
        expect(at(DateTime(2026, 11, 26, 17, 0, 0, 1)), isTrue);
        expect(at(DateTime(2026, 11, 26, 23, 59, 59, 999)), isTrue);
        expect(at(DateTime(2026, 11, 27)), isFalse);
        expect(at(DateTime(2026, 11, 27, 0, 30)), isFalse);
        expect(at(DateTime(2026, 11, 25, 20)), isFalse);
        expect(at(DateTime(2026, 11, 26, 9)), isFalse);
      });

      test('reads the same moment as UTC or as local in $name', () {
        setDeviceZone(zone);
        final day = DateTime(2026, 11, 26);
        final local = DateTime(2026, 11, 26, 17);
        expect(isTonight(_event(local), day), isTrue);
        expect(isTonight(_event(local.toUtc()), day), isTrue);
        expect(isTonight(_event(local.toUtc()), day.toUtc()), isTrue);
      });
    }

    test('an item without a time is never on tonight', () {
      final day = DateTime(2026, 11, 26);
      for (final kind in CalendarDateKind.values) {
        if (kind == CalendarDateKind.airDate) continue;
        expect(
          isTonight(_event(DateTime(2026, 11, 26, 20), kind: kind), day),
          isFalse,
          reason: '$kind',
        );
      }
    });

    test('the long day of the clock change still ends at local midnight', () {
      setDeviceZone('America/Los_Angeles');
      final day = DateTime(2026, 11, 1);
      final window = tonightOf(day);

      expect(window.from, DateTime(2026, 11, 1, 17));
      expect(window.to, DateTime(2026, 11, 2));
      expect(window.to.difference(window.from), const Duration(hours: 7));
      expect(
        isTonight(_event(DateTime(2026, 11, 1, 23, 59).toUtc()), day),
        isTrue,
      );
      expect(isTonight(_event(DateTime(2026, 11, 2).toUtc()), day), isFalse);
    });

    test('the short day of the clock change still ends at local midnight', () {
      setDeviceZone('America/Los_Angeles');
      final day = DateTime(2026, 3, 8);
      final window = tonightOf(day);

      expect(window.from, DateTime(2026, 3, 8, 17));
      expect(window.to, DateTime(2026, 3, 9));
      expect(window.to.difference(window.from), const Duration(hours: 7));
      expect(isTonight(_event(DateTime(2026, 3, 8, 17).toUtc()), day), isTrue);
      expect(isTonight(_event(DateTime(2026, 3, 9).toUtc()), day), isFalse);
    });
  });

  group('the next day with something', () {
    final today = DateTime(2026, 11, 26);

    test('is the earliest day after today', () {
      expect(
        nextBusyDay(today, [
          DateTime(2026, 11, 30),
          DateTime(2026, 11, 28),
          DateTime(2026, 12, 2),
        ]),
        DateTime(2026, 11, 28),
      );
    });

    test('ignores today and the days before it', () {
      expect(nextBusyDay(today, [today, DateTime(2026, 11, 20)]), isNull);
      expect(
        nextBusyDay(today, [today, DateTime(2026, 11, 27)]),
        DateTime(2026, 11, 27),
      );
    });

    test('is nothing when there is nothing', () {
      expect(nextBusyDay(today, const []), isNull);
    });
  });
}
