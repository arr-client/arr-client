library;

import 'package:core/core.dart';

JsonObject asObject(Object? json) =>
    json is JsonObject ? json : throw const FormatException('Not an object');

List<JsonObject> asObjects(Object? json) => json is List<Object?>
    ? [for (final entry in json) asObject(entry)]
    : throw const FormatException('Not a list');

JsonObject objectIn(JsonObject record, String field) => switch (record[field]) {
  final JsonObject object => object,
  _ => const {},
};

int requireInt(JsonObject record, String field) => switch (record[field]) {
  final int value => value,
  _ => throw const FormatException('A number is missing'),
};

String requireText(JsonObject record, String field) =>
    optionalText(record, field) ??
    (throw const FormatException('A text is missing'));

String? optionalText(JsonObject record, String field) =>
    switch (record[field]) {
      final String value when value.isNotEmpty => value,
      _ => null,
    };

num? optionalNumber(JsonObject record, String field) => switch (record[field]) {
  final num value when value.isFinite => value,
  _ => null,
};

int? optionalPositive(JsonObject record, String field) =>
    switch (record[field]) {
      final int value when value > 0 => value,
      _ => null,
    };

DateTime? optionalTime(JsonObject record, String field) =>
    DateTime.tryParse(optionalText(record, field) ?? '')?.toUtc();
