library;

import 'dart:convert';
import 'dart:isolate';

import 'package:core/core.dart';

import 'log_text.dart';

const logKept = 2000;

const _offIsolateAbove = 1024 * 1024;

const _millisecondsFrom = 100000000000;

final class LogSnapshot {
  const LogSnapshot(this.entries, {required this.truncated});

  final List<ServerLogEntry> entries;

  final bool truncated;
}

Future<LogSnapshot?> readLogSnapshot(String text) =>
    text.length > _offIsolateAbove
    ? Isolate.run(() => _parsed(text))
    : Future.value(_parsed(text));

LogSnapshot? _parsed(String text) {
  try {
    return _parse(text);
  } on FormatException {
    return null;
  }
}

LogSnapshot _parse(String text) {
  final all = switch (jsonDecode(text)) {
    final List<Object?> items => items,
    _ => throw const FormatException('Not a list'),
  };
  final records = <ServerLogEntry>[];
  for (var at = all.length - 1; at >= 0 && records.length < logKept; at--) {
    if (all[at] case final Map<String, Object?> record) {
      if (_entry(record) case final entry?) records.add(entry);
    } else {
      throw const FormatException('Not an entry');
    }
  }
  return LogSnapshot(
    List.unmodifiable(records),
    truncated: all.length > logKept,
  );
}

ServerLogEntry? _entry(Map<String, Object?> record) {
  final id = record['id'];
  if (id is! int || id < 0) return null;
  final message = switch (record['message']) {
    final String text => tidyLogMessage(text),
    _ => '',
  };
  return ServerLogEntry(
    id: id,
    level: _level(record['type']),
    message: message,
    time: _time(record['timestamp']),
  );
}

ServerLogLevel _level(Object? type) => switch (type) {
  1 => ServerLogLevel.info,
  2 => ServerLogLevel.debug,
  4 => ServerLogLevel.warn,
  8 => ServerLogLevel.error,
  _ => ServerLogLevel.unknown,
};

DateTime? _time(Object? stamp) {
  if (stamp is! int || stamp < 0) return null;
  final millis = stamp >= _millisecondsFrom ? stamp : stamp * 1000;
  if (millis > 8640000000000000) return null;
  return DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
}

ServerLogPage pageOfLog(
  LogSnapshot log, {
  required ServerLogLevel? atLeast,
  required int page,
  required int pageSize,
}) {
  final wanted = [
    for (final entry in log.entries)
      if (atLeast == null ||
          (entry.level != ServerLogLevel.unknown &&
              entry.level.index >= atLeast.index))
        entry,
  ];
  final first = (page - 1) * pageSize;
  final shown = first >= wanted.length
      ? const <ServerLogEntry>[]
      : wanted.sublist(first, (first + pageSize).clamp(0, wanted.length));
  return ServerLogPage(
    page: page,
    total: wanted.length,
    limit: logKept,
    truncated: log.truncated,
    entries: shown,
  );
}
