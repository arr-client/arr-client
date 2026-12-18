import 'package:core/core.dart';

import '../json_reading.dart';
import '../servarr_client.dart';

Future<Map<int, String>> readQualityCutoffs(ServarrClient client) async =>
    switch (await client.read('qualityprofile', qualityCutoffsOf)) {
      Ok(:final value) => value,
      Err() => const {},
    };

Map<int, String> qualityCutoffsOf(Object? json) {
  String? name(JsonObject item, int cutoff) {
    final quality = item['quality'];
    if (quality is JsonObject && quality['id'] == cutoff) {
      return _named(quality);
    }
    if (quality == null && item['id'] == cutoff) {
      return _named(item);
    }
    return null;
  }

  final cutoffs = <int, String>{};
  for (final profile in asObjects(json)) {
    final id = profile['id'];
    final cutoff = profile['cutoff'];
    if (id is! int || cutoff is! int) continue;
    final items = profile['items'];
    for (final item
        in items is List<Object?> ? asObjects(items) : <JsonObject>[]) {
      if (name(item, cutoff) case final found?) {
        cutoffs[id] = found;
        break;
      }
    }
  }
  return cutoffs;
}

String? _named(JsonObject object) => switch (optionalString(object, 'name')) {
  final String name when name.isNotEmpty => name,
  _ => null,
};
