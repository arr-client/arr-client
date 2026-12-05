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
