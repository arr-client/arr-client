library;

import 'package:core/core.dart';

const diskWarningPercent = 80;
const diskDangerPercent = 90;

enum DiskLevel { ok, warning, danger, unknown }

int _used(DiskSpace disk) {
  final used = disk.total - disk.free;
  return used < 0 ? 0 : used;
}

DiskLevel diskLevel(DiskSpace disk) {
  if (disk.total <= 0) return DiskLevel.unknown;
  final used = _used(disk) * 100;
  if (used > diskDangerPercent * disk.total) return DiskLevel.danger;
  if (used > diskWarningPercent * disk.total) return DiskLevel.warning;
  return DiskLevel.ok;
}

int? diskUsedPercent(DiskSpace disk) {
  if (disk.total <= 0) return null;
  final percent = (_used(disk) * 100 + disk.total - 1) ~/ disk.total;
  if (percent >= 100 && disk.free > 0) return 99;
  return percent > 100 ? 100 : percent;
}

double? diskUsedFraction(DiskSpace disk) {
  if (disk.total <= 0) return null;
  return (_used(disk) / disk.total).clamp(0.0, 1.0);
}

const healthOrder = [
  HealthLevel.error,
  HealthLevel.warning,
  HealthLevel.unknown,
  HealthLevel.notice,
];

List<HealthIssue> healthByLevel(List<HealthIssue> issues) => [
  for (final level in healthOrder)
    for (final issue in issues)
      if (issue.level == level) issue,
];

enum ScheduleState { running, queued, overdue, scheduled }

ScheduleState scheduleState(
  ScheduledTask task,
  List<ServerTask> commands,
  DateTime now,
) {
  if (task.running) return ScheduleState.running;
  final command = task.command;
  if (command != null) {
    final mine = [
      for (final candidate in commands)
        if (candidate.name == command && candidate.isRunning) candidate,
    ];
    if (mine.any((candidate) => candidate.status == CommandStatus.started)) {
      return ScheduleState.running;
    }
    if (mine.isNotEmpty) return ScheduleState.queued;
  }
  return task.isOverdue(now) ? ScheduleState.overdue : ScheduleState.scheduled;
}

List<(ScheduledTask, ScheduleState)> scheduleOrder(
  List<ScheduledTask> tasks,
  List<ServerTask> commands,
  DateTime now,
) =>
    [for (final task in tasks) (task, scheduleState(task, commands, now))]
      ..sort((a, b) {
        final byState = a.$2.index.compareTo(b.$2.index);
        if (byState != 0) return byState;
        final aNext = a.$1.nextRun;
        final bNext = b.$1.nextRun;
        if (aNext != null && bNext != null) {
          final byTime = aNext.compareTo(bNext);
          if (byTime != 0) return byTime;
        } else if (aNext != null) {
          return -1;
        } else if (bNext != null) {
          return 1;
        }
        return a.$1.name.compareTo(b.$1.name);
      });

enum SpanUnit { seconds, minutes, hours, days }

typedef Span = ({SpanUnit unit, int count});

Span intervalSpan(Duration interval) {
  final minutes = interval.inMinutes;
  if (minutes > 0 && minutes % Duration.minutesPerDay == 0) {
    return (unit: SpanUnit.days, count: minutes ~/ Duration.minutesPerDay);
  }
  if (minutes > 0 && minutes % Duration.minutesPerHour == 0) {
    return (unit: SpanUnit.hours, count: minutes ~/ Duration.minutesPerHour);
  }
  return (unit: SpanUnit.minutes, count: minutes);
}

Span? durationSpan(Duration duration) {
  if (duration.inDays > 0) {
    return (unit: SpanUnit.days, count: duration.inDays);
  }
  if (duration.inHours > 0) {
    return (unit: SpanUnit.hours, count: duration.inHours);
  }
  if (duration.inMinutes > 0) {
    return (unit: SpanUnit.minutes, count: duration.inMinutes);
  }
  if (duration.inSeconds > 0) {
    return (unit: SpanUnit.seconds, count: duration.inSeconds);
  }
  return null;
}

const eventPageSize = 50;
const eventCap = 500;
const eventTextCap = 20000;

final _controls = RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]');

String boundedText(String text, {int cap = eventTextCap}) {
  final clean = text.replaceAll('\r\n', '\n').replaceAll(_controls, '\u{fffd}');
  final runes = clean.runes;
  if (runes.length <= cap) return clean;
  return String.fromCharCodes(runes.take(cap));
}

bool isShortened(String text, {int cap = eventTextCap}) =>
    text.runes.length > cap;

String preview(String text, {int cap = 160}) {
  final line = oneLine(text);
  final runes = line.runes;
  if (runes.length <= cap) return line;
  return '${String.fromCharCodes(runes.take(cap))}…';
}

String oneLine(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();

ServerUpdate? installedUpdate(List<ServerUpdate> updates) {
  for (final update in updates) {
    if (update.installed) return update;
  }
  return null;
}

ServerUpdate? latestUpdate(List<ServerUpdate> updates) {
  for (final update in updates) {
    if (update.latest) return update;
  }
  return null;
}

List<ServerTask> runningTasks(List<ServerTask> tasks) =>
    [
      for (final task in tasks)
        if (task.isRunning) task,
    ]..sort((a, b) {
      final started = (b.status == CommandStatus.started ? 1 : 0).compareTo(
        a.status == CommandStatus.started ? 1 : 0,
      );
      if (started != 0) return started;
      final aTime = a.started ?? a.queued;
      final bTime = b.started ?? b.queued;
      if (aTime != null && bTime != null) {
        final byTime = aTime.compareTo(bTime);
        if (byTime != 0) return byTime;
      }
      return a.id.compareTo(b.id);
    });

List<ServerTask> finishedTasks(List<ServerTask> tasks) =>
    [
      for (final task in tasks)
        if (task.isFinished) task,
    ]..sort((a, b) {
      final failed = (b.status == CommandStatus.failed ? 1 : 0).compareTo(
        a.status == CommandStatus.failed ? 1 : 0,
      );
      if (failed != 0) return failed;
      final byTime = (b.ended?.millisecondsSinceEpoch ?? 0).compareTo(
        a.ended?.millisecondsSinceEpoch ?? 0,
      );
      if (byTime != 0) return byTime;
      return b.id.compareTo(a.id);
    });
