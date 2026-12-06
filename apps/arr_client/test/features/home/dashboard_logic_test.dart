library;

import 'package:arr_client/features/home/dashboard/dashboard_logic.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEvent _episode(
  DateTime at, {
  int id = 1,
  Duration runtime = const Duration(minutes: 30),
  ItemState state = ItemState.missing,
}) => CalendarEvent(
  itemRef: ItemRef(instanceId: 'a', kind: MediaKind.episode, remoteId: id),
  title: 'Episode $id',
  date: at.toUtc(),
  dateKind: CalendarDateKind.airDate,
  state: state,
  slot: EpisodeSlot(
    hasFile: state == ItemState.downloaded,
    downloading: state == ItemState.downloading,
    monitored: state != ItemState.unmonitored,
    runtime: runtime,
  ),
);

ImportedItem _import(DateTime at, [String title = 'Show']) =>
    ImportedItem(title: title, importedAt: at.toUtc());

void main() {
  final airs = DateTime(2026, 11, 26, 21);

  group('on air', () {
    test('is not on air before the air time', () {
      expect(
        isOnAir(_episode(airs), airs.subtract(const Duration(seconds: 1))),
        isFalse,
      );
    });

    test('is not on air at the air time itself', () {
      expect(isOnAir(_episode(airs), airs), isFalse);
    });

    test('is on air from just after the air time', () {
      expect(
        isOnAir(_episode(airs), airs.add(const Duration(microseconds: 1))),
        isTrue,
      );
    });

    test('is on air until the last moment of the runtime', () {
      final last = airs.add(const Duration(minutes: 30));
      expect(
        isOnAir(_episode(airs), last.subtract(const Duration(microseconds: 1))),
        isTrue,
      );
    });

    test('is not on air from the end of the runtime', () {
      expect(
        isOnAir(_episode(airs), airs.add(const Duration(minutes: 30))),
        isFalse,
      );
    });

    test('is not on air once the episode is downloaded', () {
      expect(
        isOnAir(
          _episode(airs, state: ItemState.downloaded),
          airs.add(const Duration(minutes: 5)),
        ),
        isFalse,
      );
    });

    test('is not on air without the slot of the episode', () {
      final bare = CalendarEvent(
        itemRef: const ItemRef(
          instanceId: 'a',
          kind: MediaKind.episode,
          remoteId: 1,
        ),
        title: 'Bare',
        date: airs.toUtc(),
        dateKind: CalendarDateKind.airDate,
        state: ItemState.missing,
      );
      expect(isOnAir(bare, airs.add(const Duration(minutes: 5))), isFalse);
    });
  });

  group('now and next', () {
    final now = DateTime(2026, 11, 26, 21, 10);

    test('lists what is on air first, then what airs next, by time', () {
      final slots = nowAndNext([
        _episode(DateTime(2026, 11, 27, 20), id: 4),
        _episode(DateTime(2026, 11, 26, 22), id: 3),
        _episode(airs, id: 1),
        _episode(DateTime(2026, 11, 26, 21, 5), id: 2),
      ], now);

      expect(slots.map((slot) => slot.event.itemRef.remoteId), [1, 2, 3, 4]);
      expect(slots.map((slot) => slot.onAir), [true, true, false, false]);
    });

    test('leaves out what has aired and is over', () {
      final slots = nowAndNext([
        _episode(DateTime(2026, 11, 26, 9), id: 1),
        _episode(DateTime(2026, 11, 26, 20, 40), id: 2),
      ], now);

      expect(slots, isEmpty);
    });

    test('keeps the order of the server for the same time', () {
      final slots = nowAndNext([
        _episode(DateTime(2026, 11, 26, 22), id: 7),
        _episode(DateTime(2026, 11, 26, 22), id: 5),
      ], now);

      expect(slots.map((slot) => slot.event.itemRef.remoteId), [7, 5]);
    });

    test('is at most as long as the limit, and keeps the nearest', () {
      final slots = nowAndNext(
        [
          for (var i = 0; i < 20; i++)
            _episode(DateTime(2026, 11, 27, i), id: i),
        ],
        now,
        limit: 3,
      );

      expect(slots.map((slot) => slot.event.itemRef.remoteId), [0, 1, 2]);
    });
  });

  group('new for you', () {
    final now = DateTime(2026, 11, 26, 12);

    test('lists the newest first', () {
      final items = newForYou([
        _import(DateTime(2026, 11, 25), 'older'),
        _import(DateTime(2026, 11, 26, 9), 'newer'),
      ], now);

      expect(items.map((item) => item.title), ['newer', 'older']);
    });

    test('leaves out what arrived before the days it looks back', () {
      final items = newForYou([
        _import(now.subtract(const Duration(days: 7, seconds: 1)), 'old'),
        _import(now.subtract(const Duration(days: 7)), 'edge'),
      ], now);

      expect(items.map((item) => item.title), ['edge']);
    });
  });

  group('the week', () {
    final from = DateTime(2026, 11, 22);
    final now = DateTime(2026, 11, 26, 12);

    test('counts what aired, what is downloaded and what is missing', () {
      final stats = WeekStats.of(
        [
          _episode(
            DateTime(2026, 11, 22, 20),
            id: 1,
            state: ItemState.downloaded,
          ),
          _episode(
            DateTime(2026, 11, 24, 20),
            id: 2,
            state: ItemState.downloaded,
          ),
          _episode(DateTime(2026, 11, 24, 21), id: 3, state: ItemState.missing),
          _episode(
            DateTime(2026, 11, 25, 21),
            id: 4,
            state: ItemState.needsAttention,
          ),
          _episode(
            DateTime(2026, 11, 26, 8),
            id: 5,
            state: ItemState.downloading,
          ),
        ],
        now,
        from,
      );

      expect(stats.aired, 5);
      expect(stats.downloaded, 2);
      expect(stats.missing, 2);
      expect(stats.percentDownloaded, 40);
    });

    test('does not count what has not aired yet', () {
      final stats = WeekStats.of(
        [
          _episode(DateTime(2026, 11, 26, 12, 0, 1), id: 1),
          _episode(DateTime(2026, 11, 27, 20), id: 2),
        ],
        now,
        from,
      );

      expect(stats.aired, 0);
      expect(stats.percentDownloaded, 0);
    });

    test('puts each episode on the day it aired, by the local day', () {
      final stats = WeekStats.of(
        [
          _episode(
            DateTime(2026, 11, 22, 23, 59),
            id: 1,
            state: ItemState.downloaded,
          ),
          _episode(DateTime(2026, 11, 23, 0, 1), id: 2),
          _episode(DateTime(2026, 11, 23, 12), id: 3),
        ],
        now,
        from,
      );

      expect(stats.days.map((day) => day.aired), [1, 2, 0, 0, 0, 0, 0]);
      expect(stats.days.map((day) => day.downloaded), [1, 0, 0, 0, 0, 0, 0]);
      expect(stats.busiestDay, 2);
    });

    test('has seven days from the first', () {
      final stats = WeekStats.of(const [], now, from);

      expect(stats.days.map((day) => day.day), [
        for (var i = 0; i < 7; i++) DateTime(2026, 11, 22 + i),
      ]);
    });

    test('leaves out an episode of another week', () {
      final stats = WeekStats.of(
        [
          _episode(DateTime(2026, 11, 21, 20)),
          _episode(DateTime(2026, 11, 29, 20), id: 2),
        ],
        DateTime(2026, 12, 5),
        from,
      );

      expect(stats.aired, 0);
    });
  });

  group('the dashboard agrees with the calendar on each status', () {
    final now = DateTime(2026, 11, 26, 12);
    final from = DateTime(2026, 11, 22);

    CalendarEvent episodeIn(CalendarStatus status) {
      final started = now.subtract(const Duration(minutes: 10));
      final ended = now.subtract(const Duration(hours: 5));
      final later = now.add(const Duration(hours: 3));
      CalendarEvent build(
        DateTime at, {
        bool hasFile = false,
        bool downloading = false,
        bool monitored = true,
      }) => CalendarEvent(
        itemRef: const ItemRef(
          instanceId: 'a',
          kind: MediaKind.episode,
          remoteId: 1,
        ),
        title: 'Episode',
        date: at.toUtc(),
        dateKind: CalendarDateKind.airDate,
        state: ItemState.missing,
        slot: EpisodeSlot(
          hasFile: hasFile,
          downloading: downloading,
          monitored: monitored,
          runtime: const Duration(minutes: 30),
        ),
      );
      return switch (status) {
        CalendarStatus.downloaded => build(started, hasFile: true),
        CalendarStatus.downloading => build(started, downloading: true),
        CalendarStatus.unmonitored => build(started, monitored: false),
        CalendarStatus.onAir => build(started),
        CalendarStatus.missing => build(ended),
        CalendarStatus.unaired => build(later),
      };
    }

    for (final status in CalendarStatus.values) {
      test('$status', () {
        final event = episodeIn(status);
        expect(event.status(now), status);

        final slots = nowAndNext([event], now);
        expect(slots.map((slot) => slot.onAir), switch (status) {
          CalendarStatus.onAir => [true],
          CalendarStatus.unaired => [false],
          _ => <bool>[],
        });

        final week = WeekStats.of([event], now, from);
        expect(week.aired, status == CalendarStatus.unaired ? 0 : 1);
        expect(week.downloaded, status == CalendarStatus.downloaded ? 1 : 0);
        expect(week.missing, status == CalendarStatus.missing ? 1 : 0);
        expect(week.downloading, status == CalendarStatus.downloading ? 1 : 0);
        expect(week.onAir, status == CalendarStatus.onAir ? 1 : 0);
        expect(week.unmonitored, status == CalendarStatus.unmonitored ? 1 : 0);
      });
    }
  });
}
