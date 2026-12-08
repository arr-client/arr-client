import 'package:core/core.dart';

import '../json_reading.dart';
import '../servarr_refs.dart';
import 'protocol_record.dart';
import 'quality_record.dart';

QueueItem queueItem(
  JsonObject record,
  ServarrRefs refs, {
  QueueEpisode? Function(JsonObject record)? episode,
  QueueDetails? Function(JsonObject record)? details,
  QueueMovie? Function(JsonObject record)? movie,
  QueueAlbum? Function(JsonObject record)? album,
  QueueBook? Function(JsonObject record)? book,
}) {
  final status = switch (record['status']) {
    'delay' => QueueStatus.delayed,
    final word => QueueStatus.values.asNameMap()[word] ?? QueueStatus.unknown,
  };
  final severity = switch (record['trackedDownloadStatus']) {
    null => QueueSeverity.ok,
    final word =>
      QueueSeverity.values.asNameMap()[word] ?? QueueSeverity.unknown,
  };
  final size = optionalNumber(record, 'size') ?? 0;
  final sizeLeft = optionalNumber(record, 'sizeleft');
  return QueueItem(
    id: requireInt(record, 'id'),
    title: optionalString(record, 'title') ?? '',
    status: status,
    trackedState: switch (record['trackedDownloadState']) {
      'importFailed' => TrackedState.importBlocked,
      final word =>
        TrackedState.values.asNameMap()[word] ?? TrackedState.unknown,
    },
    severity: severity,
    progress: QueueItem.progressFrom(size: size, sizeLeft: sizeLeft ?? size),
    sizeLeft: sizeLeft?.toInt() ?? 0,
    protocol: recordProtocol(record['protocol']),
    downloadId: optionalString(record, 'downloadId'),
    itemRef: refs.item,
    parent: refs.parent,
    eta: _timeSpan(optionalString(record, 'timeleft')),
    quality: recordQuality(record['quality']),
    downloadClient: optionalString(record, 'downloadClient'),
    messages: _messages(record),
    episode: episode?.call(record),
    size: size.toInt(),
    details: details?.call(record),
    movie: movie?.call(record),
    album: album?.call(record),
    book: book?.call(record),
    needsManualImport:
        status == QueueStatus.completed && severity == QueueSeverity.warning,
  );
}

List<String> _messages(JsonObject record) {
  final messages = [?optionalString(record, 'errorMessage')];
  if (record['statusMessages'] case final List<Object?> entries) {
    for (final entry in entries.whereType<JsonObject>()) {
      final own = switch (entry['messages']) {
        final List<Object?> list => list.whereType<String>().toList(),
        _ => const <String>[],
      };
      if (own.isEmpty) {
        messages.addAll([?optionalString(entry, 'title')]);
      } else {
        messages.addAll(own);
      }
    }
  }
  return messages;
}

final _timeSpanPattern = RegExp(
  r'^(?:(\d{1,7})\.)?(\d{2}):(\d{2}):(\d{2})(?:\.(\d{1,7}))?$',
);

Duration? _timeSpan(String? text) {
  final match = text == null ? null : _timeSpanPattern.firstMatch(text);
  if (match == null) return null;
  int part(int group) => int.parse(match[group] ?? '0');
  return Duration(
    days: part(1),
    hours: part(2),
    minutes: part(3),
    seconds: part(4),
    microseconds: int.parse((match[5] ?? '').padRight(7, '0')) ~/ 10,
  );
}
