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
  });

  final int id;

  final String name;

  final String? command;

  final Duration interval;

  final DateTime? lastRun;

  final DateTime? nextRun;

  final Duration? lastDuration;

  bool get hasRun => lastRun != null;

  bool isOverdue(DateTime now) => switch (nextRun) {
    final next? => now.isAfter(next.add(overdueGrace)),
    null => false,
  };
}
