import 'command_status.dart';

final class ServerTask {
  const ServerTask({
    required this.id,
    required this.name,
    required this.status,
    this.label,
    this.queued,
    this.started,
  });

  final int id;

  final String name;

  final String? label;

  final CommandStatus status;

  final DateTime? queued;

  final DateTime? started;

  bool get isRunning =>
      status == CommandStatus.queued || status == CommandStatus.started;

  String get title => switch (label) {
    final text? when text.isNotEmpty => text,
    _ => name,
  };
}
