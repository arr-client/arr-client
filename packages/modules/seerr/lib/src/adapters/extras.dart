library;

import 'package:core/core.dart';

import 'records.dart';
import 'server.dart';

const _castLimit = 40;

const _profileSize = 'w185';

const _portraitSize = 'h632';

final class PersonRef {
  const PersonRef({required this.id, required this.name, this.photo});

  final int id;

  final String name;

  final MediaImage? photo;
}

final class CastMember {
  const CastMember({required this.person, this.character});

  final PersonRef person;

  final String? character;
}

final class CollectionRef {
  const CollectionRef({required this.id, required this.name});

  final int id;

  final String name;
}

final class TitleExtras {
  const TitleExtras({
    this.cast = const [],
    this.directors = const [],
    this.creators = const [],
    this.collection,
  });

  final List<CastMember> cast;

  final List<PersonRef> directors;

  final List<PersonRef> creators;

  final CollectionRef? collection;
}

final class TitleCollection {
  const TitleCollection({
    required this.id,
    required this.name,
    required this.parts,
    this.overview,
  });

  final int id;

  final String name;

  final String? overview;

  final List<DiscoveryTitle> parts;
}

final class PersonDetail {
  const PersonDetail({
    required this.id,
    required this.name,
    this.department,
    this.birthday,
    this.deathday,
    this.placeOfBirth,
    this.biography,
    this.portrait,
  });

  final int id;

  final String name;

  final String? department;

  final DateTime? birthday;

  final DateTime? deathday;

  final String? placeOfBirth;

  final String? biography;

  final MediaImage? portrait;
}

final class PersonCredit {
  const PersonCredit({required this.title, this.role});

  final DiscoveryTitle title;

  final String? role;
}

final class PersonCredits {
  const PersonCredits({this.cast = const [], this.crew = const []});

  final List<PersonCredit> cast;

  final List<PersonCredit> crew;
}

final class HideRules {
  const HideRules({
    this.available = false,
    this.requested = false,
    this.blocklisted = false,
  });

  final bool available;

  final bool requested;

  final bool blocklisted;

  bool get any => available || requested || blocklisted;

  bool hides(DiscoveryTitle title) =>
      (available &&
          (title.availability == Availability.available ||
              title.availability == Availability.partial)) ||
      (blocklisted && title.availability == Availability.blocklisted) ||
      (requested && title.hasActiveRequest);
}

HideRules hideRules(JsonObject settings) => HideRules(
  available: settings['hideAvailable'] == true,
  requested: settings['hideRequested'] == true,
  blocklisted:
      settings['hideBlocklisted'] == true ||
      settings['hideBlacklisted'] == true,
);

String? _text(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

PersonRef? _person(
  Object? value, {
  required SeerrServer server,
  required bool? cacheImages,
}) {
  if (value is! JsonObject) return null;
  final id = value['id'];
  final name = _text(value['name']);
  if (id is! int || name == null) return null;
  return PersonRef(
    id: id,
    name: name,
    photo: tmdbPicture(
      MediaImageType.headshot,
      value['profilePath'] ?? value['profile_path'],
      _profileSize,
      server,
      cacheImages,
    ),
  );
}

bool _hasPhotoPath(Object? value) =>
    value is JsonObject &&
    (value['profilePath'] is String || value['profile_path'] is String);

bool anyPhotoPath(JsonObject object) {
  final credits = object['credits'];
  return [
    ..._list(credits is JsonObject ? credits['cast'] : null),
    ..._list(credits is JsonObject ? credits['crew'] : null),
    ..._list(object['createdBy']),
  ].any(_hasPhotoPath);
}

List<Object?> _list(Object? value) => value is List<Object?> ? value : const [];

TitleExtras titleExtras(
  JsonObject object,
  DiscoveryMediaType type, {
  required SeerrServer server,
  required bool? cacheImages,
}) {
  PersonRef? person(Object? entry) =>
      _person(entry, server: server, cacheImages: cacheImages);
  final credits = object['credits'];
  final cast = credits is JsonObject ? credits['cast'] : null;
  final crew = credits is JsonObject ? credits['crew'] : null;
  final collection = object['collection'];
  return TitleExtras(
    cast: [
      for (final entry in _list(cast))
        if (person(entry) case final found?)
          CastMember(
            person: found,
            character: _text((entry! as JsonObject)['character']),
          ),
    ].take(_castLimit).toList(),
    directors: type == DiscoveryMediaType.movie
        ? _unique([
            for (final entry in _list(crew))
              if (entry is JsonObject && entry['job'] == 'Director')
                ?person(entry),
          ])
        : const [],
    creators: type == DiscoveryMediaType.series
        ? _unique([
            for (final entry in _list(object['createdBy'])) ?person(entry),
          ])
        : const [],
    collection: collection is JsonObject && collection['id'] is int
        ? switch (_text(collection['name'])) {
            final name? => CollectionRef(
              id: collection['id']! as int,
              name: name,
            ),
            null => null,
          }
        : null,
  );
}

List<PersonRef> _unique(List<PersonRef> people) {
  final seen = <int>{};
  return [
    for (final person in people)
      if (seen.add(person.id)) person,
  ];
}

PersonDetail personDetail(
  JsonObject object, {
  required SeerrServer server,
  required bool? cacheImages,
}) => PersonDetail(
  id: requireInt(object, 'id'),
  name: requireString(object, 'name'),
  department: _text(object['knownForDepartment']),
  birthday: _date(object['birthday']),
  deathday: _date(object['deathday']),
  placeOfBirth: _text(object['placeOfBirth']),
  biography: _text(object['biography']),
  portrait: tmdbPicture(
    MediaImageType.headshot,
    object['profilePath'],
    _portraitSize,
    server,
    cacheImages,
  ),
);
