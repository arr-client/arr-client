library;

import 'package:arr_client/features/status/status_logic.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.utc(2026, 11, 26, 12);

ScheduledTask _task({
  int id = 1,
  String name = 'Rss Sync',
  String? command = 'RssSync',
  DateTime? next,
}) => ScheduledTask(
  id: id,
  name: name,
  command: command,
  interval: const Duration(minutes: 15),
  nextRun: next,
);

ServerTask _command(String name, CommandStatus status) =>
    ServerTask(id: 1, name: name, status: status);

void main() {
  group('the state of a scheduled task', () {
    test('is running when a command of its name has started', () {
      expect(
        scheduleState(_task(), [
          _command('RssSync', CommandStatus.started),
        ], _now),
        ScheduleState.running,
      );
    });

    test('is queued when a command of its name waits', () {
      expect(
        scheduleState(_task(), [
          _command('RssSync', CommandStatus.queued),
        ], _now),
        ScheduleState.queued,
      );
    });

    test('running wins over queued', () {
      expect(
        scheduleState(_task(), [
          _command('RssSync', CommandStatus.queued),
          _command('RssSync', CommandStatus.started),
        ], _now),
        ScheduleState.running,
      );
    });

    test('ignores finished commands and commands of other names', () {
      expect(
        scheduleState(_task(next: _now.add(const Duration(minutes: 1))), [
          _command('RssSync', CommandStatus.completed),
          _command('RssSync', CommandStatus.failed),
          _command('Backup', CommandStatus.started),
        ], _now),
        ScheduleState.scheduled,
      );
    });

    test('a task without a command name is never running', () {
      expect(
        scheduleState(_task(command: null), [
          _command('RssSync', CommandStatus.started),
        ], _now),
        ScheduleState.scheduled,
      );
    });

    for (final (minutes, state) in [
      (-1, ScheduleState.scheduled),
      (0, ScheduleState.scheduled),
      (4, ScheduleState.scheduled),
      (5, ScheduleState.scheduled),
      (6, ScheduleState.overdue),
      (600, ScheduleState.overdue),
    ]) {
      test('is $state when the next run was $minutes minutes ago', () {
        expect(
          scheduleState(
            _task(next: _now.subtract(Duration(minutes: minutes))),
            const [],
            _now,
          ),
          state,
        );
      });
    }

    test('is scheduled when there is no next run', () {
      expect(scheduleState(_task(), const [], _now), ScheduleState.scheduled);
    });

    test('is running when the server says the task runs, with no command', () {
      const running = ScheduledTask(
        id: 1,
        name: 'Sync',
        interval: Duration.zero,
        running: true,
      );

      expect(scheduleState(running, const [], _now), ScheduleState.running);
      expect(
        scheduleState(
          ScheduledTask(
            id: 1,
            name: 'Sync',
            interval: Duration.zero,
            running: true,
            nextRun: _now.subtract(const Duration(hours: 1)),
          ),
          const [],
          _now,
        ),
        ScheduleState.running,
      );
    });
  });

  test('tasks are ordered by state, then next run, then name', () {
    final tasks = [
      _task(
        id: 1,
        name: 'B late',
        next: _now.subtract(const Duration(hours: 1)),
      ),
      _task(id: 2, name: 'D soon', next: _now.add(const Duration(minutes: 1))),
      _task(id: 3, name: 'A none'),
      _task(id: 4, name: 'C later', next: _now.add(const Duration(hours: 1))),
      _task(id: 5, name: 'E running', command: 'Run'),
      _task(id: 6, name: 'F queued', command: 'Wait'),
      _task(id: 7, name: 'A soon', next: _now.add(const Duration(minutes: 1))),
    ];

    final order = scheduleOrder(tasks, [
      _command('Run', CommandStatus.started),
      _command('Wait', CommandStatus.queued),
    ], _now);

    expect(order.map((entry) => entry.$1.name), [
      'E running',
      'F queued',
      'B late',
      'A soon',
      'D soon',
      'C later',
      'A none',
    ]);
  });

  group('an interval is spoken in its largest whole unit', () {
    for (final (minutes, unit, count) in [
      (1, SpanUnit.minutes, 1),
      (15, SpanUnit.minutes, 15),
      (90, SpanUnit.minutes, 90),
      (60, SpanUnit.hours, 1),
      (360, SpanUnit.hours, 6),
      (1440, SpanUnit.days, 1),
      (10080, SpanUnit.days, 7),
      (2880, SpanUnit.days, 2),
      (1500, SpanUnit.hours, 25),
      (1501, SpanUnit.minutes, 1501),
    ]) {
      test('$minutes minutes is $count $unit', () {
        expect(intervalSpan(Duration(minutes: minutes)), (
          unit: unit,
          count: count,
        ));
      });
    }
  });

  group('a duration is rounded down to its largest unit', () {
    test('under a second has no span', () {
      expect(durationSpan(const Duration(milliseconds: 999)), isNull);
      expect(durationSpan(Duration.zero), isNull);
    });

    for (final (duration, unit, count) in [
      (const Duration(seconds: 1), SpanUnit.seconds, 1),
      (const Duration(seconds: 59, milliseconds: 900), SpanUnit.seconds, 59),
      (const Duration(seconds: 90), SpanUnit.minutes, 1),
      (const Duration(minutes: 59), SpanUnit.minutes, 59),
      (const Duration(hours: 2, minutes: 30), SpanUnit.hours, 2),
      (const Duration(days: 3, hours: 5), SpanUnit.days, 3),
    ]) {
      test('$duration is $count $unit', () {
        expect(durationSpan(duration), (unit: unit, count: count));
      });
    }
  });

  group('text from a server is bounded', () {
    test('keeps line breaks and normal text', () {
      expect(boundedText('a\nb\r\nc'), 'a\nb\nc');
    });

    test('replaces control characters', () {
      expect(boundedText('a\u0000b\u0007c'), 'a\u{fffd}b\u{fffd}c');
    });

    test('cuts at the cap by characters, not bytes', () {
      expect(boundedText('é' * 30, cap: 10), 'é' * 10);
      expect(boundedText('x' * 30000).length, eventTextCap);
    });

    test('knows when it was cut', () {
      expect(isShortened('x' * eventTextCap), isFalse);
      expect(isShortened('x' * (eventTextCap + 1)), isTrue);
    });

    test('a preview is one line with an ellipsis', () {
      expect(preview('a\n  b\t c'), 'a b c');
      expect(preview('x' * 200, cap: 10), '${'x' * 10}…');
      expect(preview('short', cap: 10), 'short');
    });
  });

  group('versions', () {
    ServerUpdate update(
      String version, {
      bool installed = false,
      bool latest = false,
      bool? installable,
    }) => ServerUpdate(
      version: version,
      installed: installed,
      latest: latest,
      installable: installable,
    );

    test('the installed and the latest are found', () {
      final updates = [
        update('3', latest: true),
        update('2', installed: true),
        update('1'),
      ];

      expect(installedUpdate(updates)?.version, '2');
      expect(latestUpdate(updates)?.version, '3');
      expect(updateAvailability(updates), UpdateAvailability.available);
    });

    test('up to date when the latest is the installed one', () {
      expect(
        updateAvailability([
          update('3', installed: true, latest: true),
          update('2'),
        ]),
        UpdateAvailability.upToDate,
      );
    });

    test('follows installable: a newer running build is up to date', () {
      expect(
        updateAvailability([
          update('3', latest: true, installable: false),
          update('2'),
        ]),
        UpdateAvailability.upToDate,
      );
      expect(
        updateAvailability([
          update('3', latest: true, installable: true),
          update('2', installed: true),
        ]),
        UpdateAvailability.available,
      );
    });

    test('not known without a latest, or without any version', () {
      expect(
        updateAvailability([update('2', installed: true)]),
        UpdateAvailability.unknown,
      );
      expect(updateAvailability(const []), UpdateAvailability.unknown);
      expect(installedUpdate(const []), isNull);
      expect(latestUpdate(const []), isNull);
    });
  });
}
