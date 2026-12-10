library;

import 'package:arr_client/features/status/status_logic.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

DiskSpace _disk(int free, int total) =>
    DiskSpace(path: '/x', free: free, total: total);

void main() {
  group('diskLevel follows the limits of Sonarr, which are over 80 and over 90 percent used', () {
    for (final (free, total, level, percent) in [
      (1000, 1000, DiskLevel.ok, 0),
      (500, 1000, DiskLevel.ok, 50),
      (200, 1000, DiskLevel.ok, 80),
      (199, 1000, DiskLevel.warning, 81),
      (100, 1000, DiskLevel.warning, 90),
      (99, 1000, DiskLevel.danger, 91),
      (1, 1000, DiskLevel.danger, 99),
      (0, 1000, DiskLevel.danger, 100),
      (2000, 1000, DiskLevel.ok, 0),
      (5, 0, DiskLevel.unknown, null),
      (5, -1, DiskLevel.unknown, null),
    ]) {
      test('$free free of $total is $level', () {
        expect(diskLevel(_disk(free, total)), level);
        expect(diskUsedPercent(_disk(free, total)), percent);
      });
    }
  });

  test('a disk that has any free space never reads 100 percent used', () {
    expect(diskUsedPercent(_disk(1, 1000000)), 99);
    expect(diskUsedPercent(_disk(0, 1000000)), 100);
  });

  test('the bar fraction is the used share, within 0 and 1', () {
    expect(diskUsedFraction(_disk(250, 1000)), 0.75);
    expect(diskUsedFraction(_disk(2000, 1000)), 0);
    expect(diskUsedFraction(_disk(0, 0)), isNull);
  });

  test('health problems are ordered error, warning, unknown, notice', () {
    HealthIssue issue(HealthLevel level, String text) =>
        HealthIssue(source: 'S', level: level, message: text);
    final ordered = healthByLevel([
      issue(HealthLevel.notice, 'n'),
      issue(HealthLevel.warning, 'w1'),
      issue(HealthLevel.unknown, 'u'),
      issue(HealthLevel.error, 'e'),
      issue(HealthLevel.warning, 'w2'),
    ]);

    expect(ordered.map((i) => i.message), ['e', 'w1', 'w2', 'u', 'n']);
  });

  test(
    'only started and queued tasks run, started first, then oldest first',
    () {
      ServerTask task(int id, CommandStatus status, [DateTime? at]) =>
          ServerTask(
            id: id,
            name: 'T$id',
            status: status,
            queued: at,
            started: at,
          );
      final running = runningTasks([
        task(1, CommandStatus.completed),
        task(2, CommandStatus.queued, DateTime.utc(2026, 1, 1, 1)),
        task(3, CommandStatus.started, DateTime.utc(2026, 1, 1, 3)),
        task(4, CommandStatus.failed),
        task(5, CommandStatus.started, DateTime.utc(2026, 1, 1, 2)),
        task(6, CommandStatus.unknown),
        task(7, CommandStatus.queued),
      ]);

      expect(running.map((t) => t.id), [5, 3, 2, 7]);
    },
  );

  test(
    'finished jobs list failed first, newest first, and only when marked',
    () {
      ServerTask task(
        int id,
        CommandStatus status, {
        DateTime? ended,
        bool marked = true,
      }) => ServerTask(
        id: id,
        name: 'T$id',
        status: status,
        ended: ended,
        finishedList: marked,
      );
      final finished = finishedTasks([
        task(1, CommandStatus.completed, ended: DateTime.utc(2026, 1, 1, 5)),
        task(2, CommandStatus.failed, ended: DateTime.utc(2026, 1, 1, 1)),
        task(3, CommandStatus.failed, ended: DateTime.utc(2026, 1, 1, 2)),
        task(4, CommandStatus.completed, ended: DateTime.utc(2026, 1, 1, 6)),
        task(5, CommandStatus.failed, marked: false),
        task(6, CommandStatus.completed, marked: false),
        task(7, CommandStatus.started),
        task(8, CommandStatus.failed),
      ]);

      expect(finished.map((t) => t.id), [3, 2, 8, 4, 1]);
      expect(runningTasks(finished), isEmpty);
    },
  );

  test('a task is titled by its label, else its name', () {
    expect(
      const ServerTask(
        id: 1,
        name: 'RssSync',
        label: 'Rss Sync',
        status: CommandStatus.started,
      ).title,
      'Rss Sync',
    );
    expect(
      const ServerTask(
        id: 1,
        name: 'RssSync',
        status: CommandStatus.started,
      ).title,
      'RssSync',
    );
  });
}
