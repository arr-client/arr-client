import 'log_level.dart';

final class LogEntry {
  const LogEntry({
    required this.time,
    required this.level,
    required this.message,
    this.error,
    this.stackTrace,
  });

  final DateTime time;

  final LogLevel level;

  final String message;

  final String? error;

  final String? stackTrace;

  @override
  String toString() => [
    '${time.toUtc().toIso8601String()} ${level.name}: $message',
    ?error,
    ?stackTrace,
  ].join('\n');
}
