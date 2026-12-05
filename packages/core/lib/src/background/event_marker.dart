library;

import 'dart:convert';

import '../models/availability.dart';
import '../models/history_event.dart';
import '../models/media_request.dart';
import '../models/request_status.dart';

typedef HistoryCursor = ({int id, DateTime date});

HistoryCursor? advanceCursor(
  HistoryCursor? cursor,
  Iterable<HistoryEvent> events,
) {
  var moved = cursor;
  for (final HistoryEvent(:id, :date) in events) {
    moved = moved == null
        ? (id: id, date: date)
        : (
            id: id > moved.id ? id : moved.id,
            date: date.isAfter(moved.date) ? date : moved.date,
          );
  }
  return moved;
}

String? encodeCursor(HistoryCursor? cursor) => cursor == null
    ? null
    : jsonEncode({
        'id': cursor.id,
        'date': cursor.date.toUtc().toIso8601String(),
      });

HistoryCursor? decodeCursor(String? text) {
  if (text == null) return null;
  final json = jsonDecode(text) as Map<String, Object?>;
  return (
    id: json['id']! as int,
    date: DateTime.parse(json['date']! as String),
  );
}

enum ConditionSeverity {
  warning,

  error;

  bool risesFrom(ConditionSeverity? before) =>
      before == null || index > before.index;
}

String encodeOpenKeys(Map<String, ConditionSeverity> keys) => jsonEncode({
  for (final MapEntry(:key, :value) in keys.entries) key: value.name,
});

Map<String, ConditionSeverity> decodeOpenKeys(String text) => {
  for (final MapEntry(:key, :value)
      in (jsonDecode(text) as Map<String, Object?>).entries)
    key: ConditionSeverity.values.byName(value! as String),
};

typedef RequestState = ({RequestStatus status, Availability availability});

RequestState requestState(MediaRequest request) =>
    (status: request.status, availability: request.availability);

String encodeSnapshot(Map<int, RequestState> snapshot) => jsonEncode({
  for (final MapEntry(:key, :value) in snapshot.entries)
    '$key': {
      'status': value.status.name,
      'availability': value.availability.name,
    },
});

Map<int, RequestState> decodeSnapshot(String text) => {
  for (final MapEntry(:key, :value)
      in (jsonDecode(text) as Map<String, Object?>).entries)
    int.parse(key): _state(value! as Map<String, Object?>),
};

RequestState _state(Map<String, Object?> json) => (
  status: RequestStatus.values.byName(json['status']! as String),
  availability: Availability.values.byName(json['availability']! as String),
);
