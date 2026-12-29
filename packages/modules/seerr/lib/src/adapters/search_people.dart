library;

import 'package:core/core.dart';

import '../routes.dart';
import 'records.dart';
import 'server.dart';

const _profileSize = 'w185';

String? _name(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

bool isPerson(JsonObject result) => result['mediaType'] == 'person';

String? knownForTitle(Object? entries) {
  if (entries is! List<Object?>) return null;
  for (final entry in entries) {
    if (entry is! JsonObject) continue;
    final name = switch (entry['mediaType']) {
      'movie' => _name(entry['title']),
      'tv' => _name(entry['name']),
      _ => null,
    };
    if (name != null) return name;
  }
  return null;
}

List<PersonHit> searchPeople(
  List<JsonObject> results, {
  required String instanceId,
  required SeerrServer server,
  required bool? cacheImages,
}) {
  final seen = <int>{};
  return [
    for (final result in results)
      if (result['adult'] != true)
        if (_name(result['name']) case final name?)
          if (result['id'] case final int id when seen.add(id))
            PersonHit(
              id: id,
              name: name,
              knownFor: knownForTitle(result['knownFor']),
              photo: tmdbPicture(
                MediaImageType.headshot,
                result['profilePath'],
                _profileSize,
                server,
                cacheImages,
              ),
              route: ModuleRoute(instanceId: instanceId, path: personPath(id)),
            ),
  ];
}
