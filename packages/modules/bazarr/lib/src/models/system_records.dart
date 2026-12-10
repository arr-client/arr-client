library;

import 'package:core/core.dart';

import 'log_text.dart';

const _nameCap = 120;
const _factCap = 200;
const _messageCap = 2000;
const _exceptionCap = 8000;
const _changeCap = 300;
const _detailCap = 200;
const _jobsCap = 200;
const _releasesCap = 20;
const _changesCap = 40;

JsonObject _object(Object? json) =>
    json is JsonObject ? json : throw const FormatException('Not an object');

List<JsonObject> _data(Object? json) => switch (_object(json)['data']) {
  final List<Object?> items => [for (final item in items) _object(item)],
  _ => throw const FormatException('Not a list'),
};

String? _text(JsonObject record, String field, {int cap = _factCap}) =>
    switch (record[field]) {
      final String value => tidyLine(value, cap: cap),
      _ => null,
    };

String? _fact(JsonObject record, String field) => switch (record[field]) {
  final String value => tidyFact(value, cap: _factCap),
  _ => null,
};

String _required(JsonObject record, String field, {int cap = _nameCap}) =>
    _text(record, field, cap: cap) ??
    (throw const FormatException('A text is missing'));

int _count(Object? value) => switch (value) {
  final int count when count >= 0 => count,
  final double count when count.isFinite && count >= 0 => count.round(),
  _ => 0,
};

bool _known(String? version) =>
    version != null && version.toLowerCase() != 'unknown';

SystemStatus readStatus(Object? json) {
  final record = _object(_object(json)['data']);
  final started = switch (record['start_time']) {
    final num seconds when seconds.isFinite && seconds > 0 =>
      DateTime.fromMillisecondsSinceEpoch(
        (seconds * 1000).round(),
        isUtc: true,
      ),
    _ => null,
  };
  final python = _text(record, 'python_version');
  final sonarr = _text(record, 'sonarr_version');
  final radarr = _text(record, 'radarr_version');
  return SystemStatus(
    version: _required(record, 'bazarr_version'),
    startTime: started,
    runtimeName: python == null ? null : 'Python',
    runtimeVersion: python,
    osName: _text(record, 'operating_system'),
    databaseType: _text(record, 'database_engine'),
    appDataPath: _fact(record, 'bazarr_config_directory'),
    startupPath: _fact(record, 'bazarr_directory'),
    packageVersion: _text(record, 'package_version'),
    timeZone: _text(record, 'timezone'),
    linkedVersions: [
      if (_known(sonarr)) LinkedVersion('Sonarr', sonarr!),
      if (_known(radarr)) LinkedVersion('Radarr', radarr!),
    ],
  );
}

List<ScheduledTask> readScheduled(Object? json) => [
  for (final (index, record) in _data(json).indexed)
    ScheduledTask(
      id: index,
      name: _required(record, 'name'),
      command: _text(record, 'job_id'),
      interval: Duration.zero,
      intervalText: switch (_text(record, 'interval')) {
        'None' => null,
        final text => text,
      },
      nextRunText: switch (_text(record, 'next_run_time')) {
        'Never' => null,
        final text => text,
      },
      running: record['job_running'] == true,
    ),
];

CommandStatus _jobStatus(String? status) => switch (status) {
  'pending' => CommandStatus.queued,
  'running' => CommandStatus.started,
  'completed' => CommandStatus.completed,
  'failed' => CommandStatus.failed,
  _ => CommandStatus.unknown,
};

double? _progress(JsonObject record) {
  if (record['is_progress'] != true) return null;
  final value = _count(record['progress_value']);
  final most = _count(record['progress_max']);
  if (most <= 0) return null;
  return (value / most).clamp(0.0, 1.0);
}

List<ServerTask> readJobs(Object? json) => [
  for (final record in _data(json).take(_jobsCap)) _job(record),
];

ServerTask _job(JsonObject record) {
  final status = _jobStatus(switch (record['status']) {
    final String text => text,
    _ => null,
  });
  final id = switch (record['job_id']) {
    final int value => value,
    _ => throw const FormatException('A number is missing'),
  };
  final time = switch (record['last_run_time']) {
    final String text => DateTime.tryParse(text)?.toUtc(),
    _ => null,
  };
  return ServerTask(
    id: id,
    name: _required(record, 'job_name'),
    status: status,
    queued: status == CommandStatus.queued ? time : null,
    started: status == CommandStatus.started ? time : null,
    progress: status == CommandStatus.started ? _progress(record) : null,
    detail: status == CommandStatus.started
        ? _text(record, 'progress_message', cap: _detailCap)
        : null,
  );
}

final _markdownLink = RegExp(r'\[([^\[\]]*)\]\([^()\s]*\)');

final _entity = RegExp(r'&(lt|gt|amp|quot|#39);');

String _unescaped(Match match) => switch (match[1]) {
  'lt' => '<',
  'gt' => '>',
  'quot' => '"',
  '#39' => "'",
  _ => '&',
};

final _fix = RegExp(r'^\s*(fix|fixed|fixes)\b', caseSensitive: false);

String? _change(Object? line) {
  if (line is! String) return null;
  final plain = line
      .replaceAllMapped(_markdownLink, (match) => match[1] ?? '')
      .replaceAllMapped(_entity, _unescaped);
  return tidyLine(plain, cap: _changeCap);
}

List<ServerUpdate> readReleases(Object? json) => [
  for (final (index, record) in _data(json).take(_releasesCap).indexed)
    _release(record, index),
];

ServerUpdate _release(JsonObject record, int index) {
  final lines = switch (record['body']) {
    final List<Object?> items => [
      for (final item in items.take(_changesCap)) ?_change(item),
    ],
    _ => const <String>[],
  };
  return ServerUpdate(
    version: _required(record, 'name'),
    installed: record['current'] == true,
    latest: index == 0,
    branch: record['prerelease'] == true ? 'prerelease' : null,
    releasedAt: switch (record['date']) {
      final String text => DateTime.tryParse(text)?.toUtc(),
      _ => null,
    },
    fixed: [
      for (final line in lines)
        if (_fix.hasMatch(line)) line,
    ],
    added: [
      for (final line in lines)
        if (!_fix.hasMatch(line)) line,
    ],
  );
}

ServerLogLevel _level(Object? type) => switch (type) {
  final String text => switch (text.trim().toUpperCase()) {
    'DEBUG' => ServerLogLevel.debug,
    'INFO' => ServerLogLevel.info,
    'WARNING' || 'WARN' => ServerLogLevel.warn,
    'ERROR' => ServerLogLevel.error,
    'CRITICAL' || 'FATAL' => ServerLogLevel.fatal,
    _ => ServerLogLevel.unknown,
  },
  _ => ServerLogLevel.unknown,
};

final _stamp = RegExp(r'^\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}:\d{2}$');

ServerLogPage readLogs(
  Object? json, {
  required ServerLogLevel? atLeast,
  required int page,
  required int pageSize,
}) {
  final records = _data(json);
  final wanted = [
    for (final record in records)
      if (atLeast == null || _atLeast(_level(record['type']), atLeast)) record,
  ];
  final first = (page - 1) * pageSize;
  final shown = first >= wanted.length
      ? const <JsonObject>[]
      : wanted.sublist(first, (first + pageSize).clamp(0, wanted.length));
  return ServerLogPage(
    page: page,
    total: wanted.length,
    entries: [
      for (final (index, record) in shown.indexed)
        _entry(record, first + index),
    ],
  );
}

bool _atLeast(ServerLogLevel level, ServerLogLevel floor) =>
    level != ServerLogLevel.unknown && level.index >= floor.index;

ServerLogEntry _entry(JsonObject record, int index) {
  final stamp = switch (record['timestamp']) {
    final String text when _stamp.hasMatch(text.trim()) => text.trim(),
    _ => null,
  };
  return ServerLogEntry(
    id: index,
    level: _level(record['type']),
    message: switch (record['message']) {
      final String text => tidyLogText(text, cap: _messageCap) ?? '',
      _ => '',
    },
    exception: switch (record['exception']) {
      final String text => tidyLogText(text, cap: _exceptionCap),
      _ => null,
    },
    timeText: stamp,
  );
}
