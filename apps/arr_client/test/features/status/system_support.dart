library;

import 'package:core/core.dart';

import 'support.dart';

List<ScheduledTask> seedScheduled() => [
  ScheduledTask(
    id: 1,
    name: 'Backup',
    command: 'Backup',
    interval: const Duration(days: 7),
    nextRun: DateTime.utc(2026, 12, 3, 9),
  ),
  ScheduledTask(
    id: 2,
    name: 'Check Health',
    command: 'CheckHealth',
    interval: const Duration(hours: 6),
    lastRun: DateTime.utc(2026, 11, 26, 6),
    nextRun: DateTime.utc(2026, 11, 26, 11, 30),
    lastDuration: const Duration(milliseconds: 700),
  ),
  ScheduledTask(
    id: 3,
    name: 'Housekeeping',
    command: 'Housekeeping',
    interval: const Duration(days: 1),
    lastRun: DateTime.utc(2026, 11, 25, 12),
    nextRun: DateTime.utc(2026, 11, 26, 11, 57),
    lastDuration: const Duration(seconds: 90),
  ),
  ScheduledTask(
    id: 4,
    name: 'Refresh Series',
    command: 'RefreshSeries',
    interval: const Duration(hours: 12),
    lastRun: DateTime.utc(2026, 11, 26),
    nextRun: DateTime.utc(2026, 11, 26, 12, 30),
    lastDuration: const Duration(minutes: 3, seconds: 20),
  ),
  ScheduledTask(
    id: 5,
    name: 'Rss Sync',
    command: 'RssSync',
    interval: const Duration(minutes: 15),
    lastRun: DateTime.utc(2026, 11, 26, 11, 55),
    nextRun: DateTime.utc(2026, 11, 26, 12, 10),
    lastDuration: const Duration(seconds: 1),
  ),
  const ScheduledTask(
    id: 6,
    name: 'Manual Task',
    command: 'Manual',
    interval: Duration.zero,
  ),
];

List<ServerUpdate> seedUpdates({bool installedIsLatest = false}) => [
  ServerUpdate(
    version: '4.0.21.3100',
    installed: installedIsLatest,
    latest: true,
    branch: 'main',
    releasedAt: DateTime.utc(2026, 11, 20),
    added: const ['Add a thing', 'Add another thing'],
    fixed: const ['Fix a crash on start'],
  ),
  ServerUpdate(
    version: '4.0.20.3014',
    installed: !installedIsLatest,
    latest: false,
    branch: 'main',
    releasedAt: DateTime.utc(2026, 9, 16),
    added: const ['Older feature'],
    fixed: const ['Older fix'],
  ),
  ServerUpdate(
    version: '4.0.19.2979',
    installed: false,
    latest: false,
    releasedAt: DateTime.utc(2026, 6, 26),
  ),
];

List<ServerLogEntry> seedEvents(
  int count, {
  ServerLogLevel level = ServerLogLevel.warn,
}) => [
  for (var id = count; id > 0; id--)
    ServerLogEntry(
      id: id,
      level: id % 7 == 0 ? ServerLogLevel.error : level,
      message: 'Event number $id happened',
      time: DateTime.utc(2026, 11, 26, 11, 59).subtract(Duration(minutes: id)),
      logger: 'Housekeeper',
    ),
];

void seedSystem(StatusHarness harness) {
  seedStatus(harness);
  harness.server
    ..scheduled = seedScheduled()
    ..updates = seedUpdates()
    ..events = seedEvents(12);
}
