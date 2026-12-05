library;

import 'package:core/core.dart';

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

Iterable<JsonObject> objectsIn(JsonObject record, String field) =>
    switch (record[field]) {
      final List<Object?> list => list.whereType<JsonObject>(),
      _ => const [],
    };
