import 'command_status.dart';

final class ServerTask {
  const ServerTask({
    required this.id,
    required this.name,
    required this.status,
    this.label,
    this.queued,
    this.started,
    this.progress,
    this.detail,
    this.ended,
    this.finishedList = false,
  });

  final int id;

  final String name;

  final String? label;

  final CommandStatus status;

  final DateTime? queued;

  final DateTime? started;

  final double? progress;

  final String? detail;

  final DateTime? ended;

  final bool finishedList;

  bool get isRunning =>
      status == CommandStatus.queued || status == CommandStatus.started;

  bool get isFinished =>
      finishedList &&
      (status == CommandStatus.completed || status == CommandStatus.failed);

  String get title => switch (label) {
    final text? when text.isNotEmpty => text,
    _ => name,
  };
}
