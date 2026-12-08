library;

import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/home/dashboard/movie_logic.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEvent _release(
  DateTime on, {
  int id = 1,
  CalendarDateKind kind = CalendarDateKind.digitalRelease,
  ItemState state = ItemState.missing,
}) => CalendarEvent(
  itemRef: ItemRef(instanceId: 'a', kind: MediaKind.movie, remoteId: id),
  title: 'Movie $id',
  date: on,
  dateKind: kind,
  state: state,
);

Movie _movie(
  int id, {
  ItemState state = ItemState.missing,
  bool monitored = true,
  bool hasFile = false,
  int size = 0,
}) => Movie(
  ref: ItemRef(instanceId: 'a', kind: MediaKind.movie, remoteId: id),
  title: 'Movie $id',
  sortTitle: 'Movie $id',
  monitored: monitored,
  state: state,
  hasFile: hasFile,
  sizeOnDisk: size,
);

QueueItem _queued(TrackedState tracked, {QueueSeverity? severity}) => QueueItem(
  id: 1,
  title: 'Download',
  status: QueueStatus.downloading,
  trackedState: tracked,
  severity: severity ?? QueueSeverity.ok,
  progress: 0.5,
  sizeLeft: 1,
  protocol: DownloadProtocol.torrent,
);

void main() {
  final today = DateTime(2026, 11, 26);

  group('the state of a release', () {
    test('keeps the state of a movie that has its file or is downloading', () {
      for (final state in [
        ItemState.downloaded,
        ItemState.downloading,
        ItemState.needsAttention,
        ItemState.unmonitored,
        ItemState.unreleased,
      ]) {
        expect(
          releaseState(_release(DateTime(2026, 12, 3), state: state), today),
          state,
        );
      }
    });

    test('is missing when a released movie has had its date', () {
      expect(
        releaseState(_release(DateTime(2026, 11, 25)), today),
        ItemState.missing,
      );
      expect(releaseState(_release(today), today), ItemState.missing);
    });

    test('is unreleased when the date of a wanted movie is still ahead', () {
      expect(
        releaseState(_release(DateTime(2026, 11, 27)), today),
        ItemState.unreleased,
      );
    });
  });

  group('upcoming releases', () {
    test('start today, come in date order and keep the server order', () {
      final releases = upcomingReleases([
        _release(DateTime(2026, 12, 1), id: 1),
        _release(DateTime(2026, 11, 25), id: 2),
        _release(DateTime(2026, 11, 26), id: 3),
        _release(DateTime(2026, 11, 28), id: 4),
        _release(DateTime(2026, 11, 28), id: 5),
      ], today);

      expect(
        [for (final event in releases) event.itemRef.remoteId],
        [3, 4, 5, 1],
      );
    });

    test('stop at the limit', () {
      final releases = upcomingReleases([
        for (var i = 0; i < 20; i++) _release(DateTime(2026, 11, 27), id: i),
      ], today);

      expect(releases, hasLength(10));
    });
  });

  group('the week', () {
    final from = DateTime(2026, 11, 22);

    test('counts the releases of its seven days, by state and kind', () {
      final week = MovieWeek.of(
        [
          _release(DateTime(2026, 11, 21), id: 1),
          _release(
            DateTime(2026, 11, 22),
            id: 2,
            state: ItemState.downloaded,
            kind: CalendarDateKind.inCinemas,
          ),
          _release(DateTime(2026, 11, 28), id: 3, state: ItemState.unreleased),
          _release(DateTime(2026, 11, 28), id: 4),
          _release(DateTime(2026, 11, 29), id: 5),
          _release(
            DateTime(2026, 11, 24),
            id: 6,
            kind: CalendarDateKind.physicalRelease,
          ),
        ],
        today,
        from,
      );

      expect(week.total, 4);
      expect(week.downloaded, 1);
      expect(week.missing, 1);
      expect(week.coming, 2);
      expect(week.released, 2);
      expect(week.kind(CalendarDateKind.inCinemas), 1);
      expect(week.kind(CalendarDateKind.digitalRelease), 2);
      expect(week.kind(CalendarDateKind.physicalRelease), 1);
      expect(week.days.map((day) => day.total), [1, 0, 1, 0, 0, 0, 2]);
      expect(week.days.map((day) => day.downloaded), [1, 0, 0, 0, 0, 0, 0]);
      expect(week.busiestDay, 2);
    });

    test('gives the percent of the released ones that are downloaded', () {
      final week = MovieWeek.of(
        [
          _release(DateTime(2026, 11, 22), id: 1, state: ItemState.downloaded),
          _release(DateTime(2026, 11, 23), id: 2),
          _release(DateTime(2026, 11, 24), id: 3),
          _release(DateTime(2026, 11, 27), id: 4),
        ],
        today,
        from,
      );

      expect(week.percentDownloaded, 33);
    });

    test('counts nothing without a file as released before its day', () {
      for (final state in [
        ItemState.missing,
        ItemState.unmonitored,
        ItemState.unreleased,
        ItemState.downloading,
        ItemState.needsAttention,
      ]) {
        final week = MovieWeek.of(
          [_release(DateTime(2026, 11, 27), state: state)],
          today,
          from,
        );

        expect(week.released, 0, reason: state.name);
        expect(week.coming, 1, reason: state.name);
      }
    });

    test('counts an unmonitored one as released from its day on', () {
      final week = MovieWeek.of(
        [
          _release(DateTime(2026, 11, 25), state: ItemState.unmonitored),
          _release(today, id: 2, state: ItemState.unmonitored),
          _release(DateTime(2026, 11, 27), id: 3, state: ItemState.downloaded),
        ],
        today,
        from,
      );

      expect(week.released, 3);
      expect(week.coming, 0);
      expect(week.count(ItemState.unmonitored), 2);
    });

    test('is empty with no release', () {
      final week = MovieWeek.of(const [], today, from);

      expect(week.total, 0);
      expect(week.percentDownloaded, 0);
      expect(week.busiestDay, 0);
    });
  });

  group('the counts of the library', () {
    test('count each movie once by what it is', () {
      final stats = MovieStats.of([
        _movie(1, state: ItemState.downloaded, hasFile: true, size: 100),
        _movie(2, state: ItemState.downloaded, hasFile: true, size: 50),
        _movie(3),
        _movie(4, state: ItemState.downloading),
        _movie(5, state: ItemState.unmonitored, monitored: false),
        _movie(6, state: ItemState.unreleased),
      ]);

      expect(stats.movies, 6);
      expect(stats.monitored, 5);
      expect(stats.onDisk, 2);
      expect(stats.missing, 1);
      expect(stats.downloading, 1);
      expect(stats.sizeOnDisk, 150);
    });

    test('are zero for an empty library', () {
      final stats = MovieStats.of(const []);

      expect(stats.movies, 0);
      expect(stats.sizeOnDisk, 0);
    });
  });

  group('what needs attention', () {
    test('is the downloads the queue rule says need it', () {
      final stuck = needingAttention([
        _queued(TrackedState.importBlocked),
        _queued(TrackedState.failed),
        _queued(TrackedState.downloading),
        _queued(TrackedState.importPending),
        _queued(TrackedState.importPending, severity: QueueSeverity.warning),
        _queued(TrackedState.imported),
      ]);

      expect(stuck.map((item) => item.trackedState), [
        TrackedState.importBlocked,
        TrackedState.failed,
        TrackedState.importPending,
      ]);
    });

    test('counts the errors of health and not its warnings', () {
      expect(
        healthErrors(const [
          HealthIssue(source: 'a', level: HealthLevel.error, message: 'a'),
          HealthIssue(source: 'b', level: HealthLevel.warning, message: 'b'),
          HealthIssue(source: 'c', level: HealthLevel.notice, message: 'c'),
          HealthIssue(source: 'd', level: HealthLevel.error, message: 'd'),
        ]),
        2,
      );
    });
  });

  group('one movie with several release dates', () {
    test('has an event for each date inside the week', () {
      final week = MovieWeek.of(
        [
          _release(
            DateTime(2026, 11, 23),
            kind: CalendarDateKind.inCinemas,
            state: ItemState.downloaded,
          ),
          _release(DateTime(2026, 11, 25), state: ItemState.downloaded),
          _release(
            DateTime(2026, 11, 26),
            kind: CalendarDateKind.physicalRelease,
            state: ItemState.downloaded,
          ),
          _release(DateTime(2026, 12, 20)),
        ],
        today,
        DateTime(2026, 11, 22),
      );

      expect(week.total, 3);
      expect(week.downloaded, 3);
      expect(week.kind(CalendarDateKind.inCinemas), 1);
      expect(week.kind(CalendarDateKind.digitalRelease), 1);
      expect(week.kind(CalendarDateKind.physicalRelease), 1);
      expect(week.days.map((day) => day.total), [0, 1, 0, 1, 1, 0, 0]);
    });
  });

  group('the day', () {
    final from = DateTime(2026, 11, 22);

    test('changes at midnight, in the local zone', () {
      final release = _release(DateTime(2026, 11, 27));

      expect(
        releaseState(release, dayOf(DateTime(2026, 11, 26, 23, 59, 59))),
        ItemState.unreleased,
      );
      expect(
        releaseState(release, dayOf(DateTime(2026, 11, 27, 0, 0, 1))),
        ItemState.missing,
      );
      expect(
        MovieWeek.of(
          [release],
          dayOf(DateTime(2026, 11, 26, 23, 59, 59)),
          from,
        ).coming,
        1,
      );
      expect(
        MovieWeek.of(
          [release],
          dayOf(DateTime(2026, 11, 27, 0, 0, 1)),
          from,
        ).missing,
        1,
      );
    });

    test('takes the local day of an instant given in UTC', () {
      final instant = DateTime.utc(2026, 11, 26, 23, 30);

      final local = instant.toLocal();

      expect(dayOf(instant), DateTime(local.year, local.month, local.day));
    });
  });

  group('a big library', () {
    test('is counted and laid out in linear time', () {
      final movies = [
        for (var i = 0; i < 10000; i++)
          _movie(
            i,
            state: i.isEven ? ItemState.downloaded : ItemState.missing,
            hasFile: i.isEven,
            size: 1,
          ),
      ];
      final events = [
        for (var i = 0; i < 10000; i++)
          _release(
            DateTime(2026, 11, 20 + i % 14),
            id: i,
            state: i.isEven ? ItemState.downloaded : ItemState.missing,
          ),
      ];
      final watch = Stopwatch()..start();

      final stats = MovieStats.of(movies);
      final week = MovieWeek.of(events, today, DateTime(2026, 11, 22));
      final upcoming = upcomingReleases(events, today);
      watch.stop();

      expect(stats.movies, 10000);
      expect(stats.onDisk, 5000);
      expect(week.total, 10000 * 7 ~/ 14);
      expect(upcoming, hasLength(10));
      expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
    });
  });
}
