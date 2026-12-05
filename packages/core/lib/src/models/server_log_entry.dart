enum ServerLogLevel { trace, debug, info, warn, error, fatal, unknown }

final class ServerLogEntry {
  const ServerLogEntry({
    required this.id,
    required this.level,
    required this.message,
    this.time,
    this.logger,
    this.exception,
    this.exceptionType,
  });

  final int id;

  final ServerLogLevel level;

  final String message;

  final DateTime? time;

  final String? logger;

  final String? exception;

  final String? exceptionType;
}

final class ServerLogPage {
  const ServerLogPage({
    required this.entries,
    required this.page,
    required this.total,
  });

  final List<ServerLogEntry> entries;

  final int page;

  final int total;
}
