library;

import 'package:core/core.dart';

import 'log_text.dart';

const _nameCap = 120;
const _factCap = 200;
const _messageCap = 2000;
const _exceptionCap = 4000;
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

final _versionShape = RegExp(r'^v?\d+(?:\.\d+)*(?:[-+._A-Za-z0-9]*)$');

String? _versionText(
  JsonObject record,
  String field,
) => switch (record[field]) {
  final String value
      when value.trim().length <= 40 && _versionShape.hasMatch(value.trim()) =>
    value.trim(),
  final String value when value.trim().toLowerCase() == 'unknown' => 'unknown',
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
  final python = _versionText(record, 'python_version');
  final sonarr = _versionText(record, 'sonarr_version');
  final radarr = _versionText(record, 'radarr_version');
  final version = _versionText(record, 'bazarr_version');
  if (version == null) throw const FormatException('A version is missing');
  return SystemStatus(
    version: version,
    startTime: started,
    runtimeName: python == null ? null : 'Python',
    runtimeVersion: python,
    osName: _text(record, 'operating_system'),
    databaseType: _text(record, 'database_engine'),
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
  final finished =
      status == CommandStatus.completed || status == CommandStatus.failed;
  return ServerTask(
    id: id,
    name: _required(record, 'job_name'),
    status: status,
    queued: status == CommandStatus.queued ? time : null,
    started: status == CommandStatus.started ? time : null,
    ended: finished ? time : null,
    finishedList: finished,
    progress: status == CommandStatus.started ? _progress(record) : null,
    detail: status == CommandStatus.started || status == CommandStatus.failed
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

const logKept = 2000;

final class LogSnapshot {
  const LogSnapshot(this.entries, {required this.truncated});

  final List<ServerLogEntry> entries;

  final bool truncated;
}

LogSnapshot readLogSnapshot(Object? json) {
  final all = switch (_object(json)['data']) {
    final List<Object?> items => items,
    _ => throw const FormatException('Not a list'),
  };
  final records = [for (final item in all.take(logKept)) _object(item)];
  final seen = <String, int>{};
  final ids = List.filled(records.length, 0);
  for (var at = records.length - 1; at >= 0; at--) {
    final record = records[at];
    final key =
        '${record['timestamp']}|${record['type']}|${record['message']}|'
        '${record['exception']}';
    final occurrence = seen.update(key, (n) => n + 1, ifAbsent: () => 0);
    ids[at] = (_fingerprint(key) + occurrence * 1000003) & _positive;
  }
  return LogSnapshot([
    for (final (at, record) in records.indexed) _entry(record, ids[at]),
  ], truncated: all.length > logKept);
}

const _positive = 0x7fffffffffffffff;

int _fingerprint(String text) {
  var hash = 0xcbf29ce484222325;
  for (final unit in text.codeUnits) {
    hash = (hash ^ unit) * 0x100000001b3;
  }
  return hash & _positive;
}

ServerLogPage pageOfLog(
  LogSnapshot log, {
  required ServerLogLevel? atLeast,
  required int page,
  required int pageSize,
}) {
  final wanted = [
    for (final entry in log.entries)
      if (atLeast == null || _atLeast(entry.level, atLeast)) entry,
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

bool _atLeast(ServerLogLevel level, ServerLogLevel floor) =>
    level != ServerLogLevel.unknown && level.index >= floor.index;

ServerLogEntry _entry(JsonObject record, int id) {
  final stamp = switch (record['timestamp']) {
    final String text when _stamp.hasMatch(text.trim()) => text.trim(),
    _ => null,
  };
  return ServerLogEntry(
    id: id,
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

final _numbers = RegExp(r'^v?(\d+(?:\.\d+)*)(.*)$', dotAll: true);

typedef _Version = ({List<int> numbers, bool preRelease});

_Version? _versionNumbers(String? text) {
  final match = text == null ? null : _numbers.firstMatch(text.trim());
  if (match == null) return null;
  final numbers = <int>[];
  for (final part in match[1]!.split('.')) {
    final number = int.tryParse(part);
    if (number == null) return null;
    numbers.add(number);
  }
  return (numbers: numbers, preRelease: match[2]!.trim().isNotEmpty);
}

int _compare(List<int> a, List<int> b) {
  for (var at = 0; at < a.length || at < b.length; at++) {
    final left = at < a.length ? a[at] : 0;
    final right = at < b.length ? b[at] : 0;
    if (left != right) return left.compareTo(right);
  }
  return 0;
}

ServerUpdate _copy(
  ServerUpdate update, {
  bool? installed,
  bool? latest,
  bool? installable,
}) => ServerUpdate(
  version: update.version,
  installed: installed ?? update.installed,
  latest: latest ?? update.latest,
  installable: installable ?? update.installable,
  branch: update.branch,
  releasedAt: update.releasedAt,
  added: update.added,
  fixed: update.fixed,
);

List<ServerUpdate> reconcileInstalled(
  List<ServerUpdate> releases,
  String? installedVersion,
) {
  if (releases.isEmpty || releases.any((release) => release.installed)) {
    return releases;
  }
  final current = _versionNumbers(installedVersion);
  final newest = _versionNumbers(releases.first.version);
  if (current == null || newest == null) {
    return [for (final release in releases) _copy(release, latest: false)];
  }
  final shown = ServerUpdate(
    version: installedVersion!.trim(),
    installed: true,
    latest: false,
  );
  final order = _compare(current.numbers, newest.numbers);
  if (order == 0 && current.preRelease) {
    return [for (final release in releases) _copy(release, latest: false)];
  }
  if (order == 0) {
    return [_copy(releases.first, installed: true), ...releases.skip(1)];
  }
  if (order > 0) {
    return [
      shown,
      _copy(releases.first, installable: false),
      ...releases.skip(1),
    ];
  }
  return [...releases, shown];
}
