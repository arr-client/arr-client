library;

import 'package:core/core.dart';

import '../api/lidarr_api.dart';
import '../models/json_fields.dart';
import '../models/library_record.dart';
import '../models/media_record.dart';
import 'monitor_options.dart';

final class LidarrLookupAdapter implements PartialLookup {
  LidarrLookupAdapter(this._api);

  final LidarrApi _api;

  @override
  Set<MediaKind> get itemKinds => const {MediaKind.artist, MediaKind.album};

  @override
  ServiceResult<List<AddCandidate>> lookup(String term) async =>
      switch (await lookupFound(term)) {
        Ok(:final value) => Ok(value.candidates),
        Err(:final error) => Err(error),
      };

  @override
  ServiceResult<LookupFound> lookupFound(String term) async {
    if (term.trim().isEmpty) return const Ok(LookupFound([]));
    final (artists, albums) = await (
      _search(MediaKind.artist, term),
      _search(MediaKind.album, term),
    ).wait;
    final found = <AddCandidate>[];
    ServiceFailure? failure;
    final failed = <MediaKind>{};
    for (final (kind, result) in [
      (MediaKind.artist, artists),
      (MediaKind.album, albums),
    ]) {
      switch (result) {
        case Err(:final error):
          failure ??= error;
          failed.add(kind);
        case Ok(:final value):
          try {
            found.addAll([
              for (final record in value) _candidate(kind, record),
            ]);
          } on FormatException {
            failure ??= const MalformedResponse();
            failed.add(kind);
          }
      }
    }
    if (failed.length == 2) return Err(failure!);
    return Ok(LookupFound(found, failure: failure, failedKinds: failed));
  }

  @override
  ServiceResult<AddCandidate> find(AddCandidate candidate) {
    _requireAddable(candidate.kind);
    return _find(candidate);
  }

  @override
  ServiceResult<AddOptions> addOptions(MediaKind kind) {
    _requireAddable(kind);
    return _addOptions();
  }

  @override
  ServiceResult<ItemRef> add(AddCandidate candidate, AddChoices choices) {
    _requireAddable(candidate.kind);
    return _add(candidate, choices);
  }

  ServiceResult<AddCandidate> _find(AddCandidate candidate) async {
    switch (await _lookupAgain(candidate)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        try {
          return Ok(_candidate(candidate.kind, value));
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }

  ServiceResult<AddOptions> _addOptions() async =>
      switch (await _api.options()) {
        Ok(:final value) => Ok(
          AddOptions(
            serverOptions: value,
            monitorOptions: lidarrMonitorOptions,
            monitorNewItemsOptions: lidarrMonitorNewItemsOptions,
          ),
        ),
        Err(:final error) => Err(error),
      };

  ServiceResult<ItemRef> _add(
    AddCandidate candidate,
    AddChoices choices,
  ) async {
    final JsonObject record;
    switch (await _record(candidate)) {
      case Ok(:final value):
        record = value;
      case Err(:final error):
        return Err(error);
    }
    if (optionalPositive(record, 'id') != null) return const Err(Conflict());
    return candidate.kind == MediaKind.artist
        ? _addArtist(record, choices)
        : _addAlbum(record, choices);
  }

  ServiceResult<ItemRef> _addArtist(
    JsonObject record,
    AddChoices choices,
  ) async {
    final JsonObject artist;
    switch (await _newArtist(record, choices, search: choices.searchNow)) {
      case Ok(:final value):
        artist = value;
      case Err(:final error):
        return Err(error);
    }
    return switch (await _api.addArtist(artist)) {
      Ok(:final value) => Ok(_api.artistRef(value)),
      Err(:final error) => Err(error),
    };
  }

  ServiceResult<ItemRef> _addAlbum(
    JsonObject record,
    AddChoices choices,
  ) async {
    var artist = objectIn(record, 'artist');
    if (artist.isEmpty) return const Err(MalformedResponse());
    if (optionalPositive(artist, 'id') == null) {
      final foreignAlbumId = optionalText(record, 'foreignAlbumId');
      switch (await _newArtist(
        artist,
        choices,
        search: false,
        albumsToMonitor: [?foreignAlbumId],
      )) {
        case Ok(:final value):
          artist = value;
        case Err(:final error):
          return Err(error);
      }
    }
    final album = <String, Object?>{
      ...record,
      'artist': artist,
      'monitored': true,
      'addOptions': <String, Object?>{'searchForNewAlbum': choices.searchNow},
    };
    return switch (await _api.addAlbum(album)) {
      Ok(:final value) => Ok(_api.albumRef(value)),
      Err(:final error) => Err(error),
    };
  }

  ServiceResult<JsonObject> _newArtist(
    JsonObject record,
    AddChoices choices, {
    required bool search,
    List<String> albumsToMonitor = const [],
  }) async {
    final String rootFolder;
    switch (await _rootFolderPath(choices.rootFolderId)) {
      case Ok(:final value):
        rootFolder = value;
      case Err(:final error):
        return Err(error);
    }
    return Ok({
      ...record,
      'rootFolderPath': rootFolder,
      'qualityProfileId': choices.qualityProfileId,
      'metadataProfileId': ?choices.metadataProfileId,
      'tags': choices.tagIds.toList(),
      'monitorNewItems': ?choices.monitorNewItemsId,
      'monitored': true,
      'addOptions': <String, Object?>{
        'monitor': choices.monitorOptionId,
        'searchForMissingAlbums': search,
        if (albumsToMonitor.isNotEmpty) 'albumsToMonitor': albumsToMonitor,
      },
    });
  }

  ServiceResult<JsonObject> _record(AddCandidate candidate) async {
    final own = candidate.sourceByInstance[_api.instanceId];
    if (own != null) return Ok(own);
    return _lookupAgain(candidate);
  }

  ServiceResult<JsonObject> _lookupAgain(AddCandidate candidate) async {
    final id = candidate.externalIds.musicBrainzId;
    if (id == null) return const Err(NotFound());
    switch (await _search(candidate.kind, 'lidarr:$id')) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        for (final record in value) {
          if (record[_foreignIdField(candidate.kind)] == id) return Ok(record);
        }
        return const Err(NotFound());
    }
  }

  ServiceResult<List<JsonObject>> _search(MediaKind kind, String term) =>
      kind == MediaKind.artist
      ? _api.lookupArtists(term)
      : _api.lookupAlbums(term);

  ServiceResult<String> _rootFolderPath(int id) async {
    switch (await _api.rootFolders()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        for (final folder in value) {
          if (folder['id'] != id) continue;
          return switch (optionalText(folder, 'path')) {
            final path? => Ok(path),
            null => const Err(MalformedResponse()),
          };
        }
        return const Err(Validation([]));
    }
  }

  AddCandidate _candidate(MediaKind kind, JsonObject record) {
    final isArtist = kind == MediaKind.artist;
    final id = optionalPositive(record, 'id');
    return AddCandidate(
      kind: kind,
      title: requireText(record, isArtist ? 'artistName' : 'title'),
      parentTitle: isArtist ? null : embeddedArtistName(record),
      externalIds: ExternalIds(
        musicBrainzId: optionalText(record, _foreignIdField(kind)),
      ),
      year: isArtist ? null : optionalTime(record, 'releaseDate')?.year,
      overview: optionalText(record, 'overview'),
      images: readImages(record['images']),
      existingRefs: [
        if (id != null) isArtist ? _api.artistRef(id) : _api.albumRef(id),
      ],
      sourceByInstance: {_api.instanceId: record},
      facts: _facts(isArtist, record),
    );
  }
}

String _foreignIdField(MediaKind kind) =>
    kind == MediaKind.artist ? 'foreignArtistId' : 'foreignAlbumId';

void _requireAddable(MediaKind kind) {
  if (kind != MediaKind.artist && kind != MediaKind.album) {
    throw ArgumentError.value(kind, 'kind', 'Lidarr adds artists and albums');
  }
}

CandidateFacts _facts(bool isArtist, JsonObject record) {
  final ratings = record['ratings'];
  final rating = ratings is JsonObject
      ? optionalNumber(ratings, 'value')
      : null;
  final secondary = switch (record['secondaryTypes']) {
    final List<Object?> list => [
      for (final type in list)
        if (type is String && type.trim().isNotEmpty) type,
    ],
    _ => const <String>[],
  };
  final typeLabel = isArtist
      ? optionalText(record, 'artistType')
      : [?optionalText(record, 'albumType'), ...secondary].join(', ');
  return CandidateFacts(
    disambiguation: optionalText(record, 'disambiguation'),
    typeLabel: typeLabel == null || typeLabel.isEmpty ? null : typeLabel,
    genres: switch (record['genres']) {
      final List<Object?> list => [
        for (final genre in list)
          if (genre is String && genre.trim().isNotEmpty) genre,
      ],
      _ => const [],
    },
    status: isArtist
        ? switch (record['status']) {
            'continuing' => SeriesStatus.continuing,
            'ended' => SeriesStatus.ended,
            _ => SeriesStatus.unknown,
          }
        : SeriesStatus.unknown,
    showsContinuing: isArtist,
    rating: rating != null && rating > 0 ? rating.toDouble() : null,
    trackCount: isArtist ? null : _trackCount(record['releases']),
  );
}

int? _trackCount(Object? releases) {
  if (releases is! List<Object?>) return null;
  final all = releases.whereType<JsonObject>().toList();
  final chosen = all.where((release) => release['monitored'] == true);
  for (final release in [...chosen, ...all]) {
    if (optionalPositive(release, 'trackCount') case final count?) {
      return count;
    }
  }
  return null;
}
