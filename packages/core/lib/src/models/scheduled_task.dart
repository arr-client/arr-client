const overdueGrace = Duration(minutes: 5);

final class ScheduledTask {
  const ScheduledTask({
    required this.id,
    required this.name,
    required this.interval,
    this.command,
    this.lastRun,
    this.nextRun,
    this.lastDuration,
    this.intervalText,
    this.nextRunText,
    this.running = false,
  });

  final int id;

  final String name;

  final String? command;

  final Duration interval;

  final DateTime? lastRun;

  final DateTime? nextRun;

  final Duration? lastDuration;

  final String? intervalText;

  final String? nextRunText;

  final bool running;

  bool get hasRun => lastRun != null;

  bool isOverdue(DateTime now) => switch (nextRun) {
    final next? => now.isAfter(next.add(overdueGrace)),
    null => false,
  };
}
