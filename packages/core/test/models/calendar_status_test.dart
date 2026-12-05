import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

final _start = DateTime.utc(2026, 11, 26, 20);
const _runtime = Duration(minutes: 45);
final _end = _start.add(_runtime);

CalendarStatus _at(
  DateTime now, {
  bool hasFile = false,
  bool downloading = false,
  bool monitored = true,
  Duration runtime = _runtime,
  DateTime? start,
}) => CalendarStatus.resolve(
  hasFile: hasFile,
  downloading: downloading,
  monitored: monitored,
  start: start ?? _start,
  runtime: runtime,
  now: now,
);

void main() {
  group('the slot of an episode', () {
    for (final (name, now, expected) in [
      (
        'a minute before the start',
        _start.subtract(const Duration(minutes: 1)),
        CalendarStatus.unaired,
      ),
      ('the start itself', _start, CalendarStatus.unaired),
      (
        'a millisecond after the start',
        _start.add(const Duration(milliseconds: 1)),
        CalendarStatus.onAir,
      ),
      (
        'the middle',
        _start.add(const Duration(minutes: 20)),
        CalendarStatus.onAir,
      ),
      (
        'a millisecond before the end',
        _end.subtract(const Duration(milliseconds: 1)),
        CalendarStatus.onAir,
      ),
      ('the end itself', _end, CalendarStatus.unaired),
      (
        'a millisecond after the end',
        _end.add(const Duration(milliseconds: 1)),
        CalendarStatus.missing,
      ),
      (
        'a day after',
        _end.add(const Duration(days: 1)),
        CalendarStatus.missing,
      ),
    ]) {
      test('is $expected at $name', () {
        expect(_at(now), expected);
      });
    }

    test('without a runtime it is never on air', () {
      for (final now in [
        _start.subtract(const Duration(seconds: 1)),
        _start,
        _start.add(const Duration(seconds: 1)),
      ]) {
        expect(
          _at(now, runtime: Duration.zero),
          now.isAfter(_start) ? CalendarStatus.missing : CalendarStatus.unaired,
        );
      }
    });
  });

  group('the order of the states', () {
    final during = _start.add(const Duration(minutes: 10));
    final after = _end.add(const Duration(hours: 1));

    test('a file wins over everything', () {
      for (final now in [
        _start.subtract(const Duration(hours: 1)),
        during,
        after,
      ]) {
        expect(
          _at(now, hasFile: true, downloading: true, monitored: false),
          CalendarStatus.downloaded,
        );
      }
    });

    test('a download wins over not being monitored and over the slot', () {
      for (final now in [
        _start.subtract(const Duration(hours: 1)),
        during,
        after,
      ]) {
        expect(
          _at(now, downloading: true, monitored: false),
          CalendarStatus.downloading,
        );
      }
    });

    test('not being monitored wins over the slot and over missing', () {
      for (final now in [
        _start.subtract(const Duration(hours: 1)),
        during,
        after,
      ]) {
        expect(_at(now, monitored: false), CalendarStatus.unmonitored);
      }
    });

    test('then on air, then missing, then unaired', () {
      expect(_at(during), CalendarStatus.onAir);
      expect(_at(after), CalendarStatus.missing);
      expect(
        _at(_start.subtract(const Duration(hours: 1))),
        CalendarStatus.unaired,
      );
    });
  });

  group('in any time zone', () {
    final instants = {
      'UTC+13': '2026-11-27T09:00:00+13:00',
      'UTC-08': '2026-11-26T12:00:00-08:00',
      'UTC+05:45': '2026-11-27T01:45:00+05:45',
    };

    for (final MapEntry(key: zone, value: text) in instants.entries) {
      test('the same instant given in $zone is the same slot', () {
        final start = DateTime.parse(text);
        expect(start.toUtc(), _start);
        for (final (offset, expected) in [
          (Duration.zero, CalendarStatus.unaired),
          (const Duration(minutes: 1), CalendarStatus.onAir),
          (const Duration(minutes: 44), CalendarStatus.onAir),
          (const Duration(minutes: 45), CalendarStatus.unaired),
          (const Duration(minutes: 46), CalendarStatus.missing),
        ]) {
          expect(
            _at(start.add(offset), start: start),
            expected,
            reason: '$offset after the start in $zone',
          );
          expect(
            _at(start.add(offset).toUtc(), start: start.toUtc()),
            expected,
          );
        }
      });
    }
  });

  test('an event without a slot has no status', () {
    final event = CalendarEvent(
      itemRef: const ItemRef(
        instanceId: 'i',
        kind: MediaKind.movie,
        remoteId: 1,
      ),
      title: 'Film',
      date: _start,
      dateKind: CalendarDateKind.digitalRelease,
      state: ItemState.missing,
    );

    expect(event.status(_start), isNull);
  });

  test('an episode slot reads the status at its own start', () {
    final slot = EpisodeSlot(
      hasFile: false,
      downloading: false,
      monitored: true,
      runtime: _runtime,
      markers: const {CalendarMarker.seasonPremiere},
    );

    expect(
      slot.status(_start, _start.add(const Duration(minutes: 5))),
      CalendarStatus.onAir,
    );
    expect(slot.isPremiere, isTrue);
  });
}
