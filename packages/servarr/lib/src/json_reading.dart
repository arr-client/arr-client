library;

import 'package:core/core.dart';

JsonObject asObject(Object? json) =>
    json is JsonObject ? json : throw const FormatException('Not an object');

List<JsonObject> asObjects(Object? json) => json is List<Object?>
    ? [for (final entry in json) asObject(entry)]
    : throw const FormatException('Not a list');

int requireInt(JsonObject object, String field) => switch (object[field]) {
  final int value => value,
  _ => throw const FormatException('A number is missing'),
};

String requireString(JsonObject object, String field) =>
    optionalString(object, field) ??
    (throw const FormatException('A text is missing'));

String? optionalString(JsonObject object, String field) =>
    switch (object[field]) {
      final String value => value,
      _ => null,
    };

num? optionalNumber(JsonObject object, String field) => switch (object[field]) {
  final num value when value.isFinite => value,
  _ => null,
};

({List<T> records, int pageSize, int totalRecords}) readPage<T>(
  Object? json,
  T Function(JsonObject record) read,
) {
  final page = asObject(json);
  final pageSize = requireInt(page, 'pageSize');
  if (pageSize <= 0) throw const FormatException('Not a page size');
  return (
    records: asObjects(page['records']).map(read).toList(),
    pageSize: pageSize,
    totalRecords: requireInt(page, 'totalRecords'),
  );
}
