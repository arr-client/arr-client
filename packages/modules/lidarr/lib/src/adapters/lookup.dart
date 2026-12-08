library;

import 'package:core/core.dart';

import '../api/lidarr_api.dart';
import '../l10n/generated/lidarr_localizations.dart';
import '../models/json_fields.dart';
import '../models/library_record.dart';
import '../models/media_record.dart';
import 'monitor_options.dart';

final class LidarrLookupAdapter
    implements PartialLookup, SearchAfterAdd, ExistingImport, ImportLists {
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
    return _addedRef(candidate, choices);
  }

  @override
  ServiceResult<AddedItem> addThenSearch(
    AddCandidate candidate,
    AddChoices choices,
  ) {
    _requireAddable(candidate.kind);
    return _add(candidate, choices);
  }

  ServiceResult<ItemRef> _addedRef(
    AddCandidate candidate,
    AddChoices choices,
  ) async => switch (await _add(candidate, choices)) {
    Ok(:final value) => Ok(value.item),
    Err(:final error) => Err(error),
  };

  @override
  ServiceResult<List<ImportRoot>> importRoots() async {
    final List<JsonObject> roots;
    switch (await _api.rootFolders()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        roots = value;
    }
    final Set<String> mapped;
    switch (await _api.artists()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        mapped = {
          for (final artist in value)
            if (optionalText(artist, 'path') case final path?) _trimmed(path),
        };
    }
    final found = <ImportRoot>[];
    for (final record in roots) {
      final int id;
      final String path;
      try {
        id = requireInt(record, 'id');
        path = requireText(record, 'path');
      } on FormatException {
        return const Err(MalformedResponse());
      }
      final accessible = record['accessible'] != false;
      final List<UnmappedFolder> folders;
      if (accessible) {
        switch (await _api.folders(_listed(path))) {
          case Err(:final error):
            return Err(error);
          case Ok(:final value):
            try {
              folders = [
                for (final directory in value)
                  if (!mapped.contains(
                    _trimmed(requireText(directory, 'path')),
                  ))
                    UnmappedFolder(
                      name: requireText(directory, 'name'),
                      path: requireText(directory, 'path'),
                      relativePath: requireText(directory, 'name'),
                    ),
              ];
            } on FormatException {
              return const Err(MalformedResponse());
            }
        }
      } else {
        folders = const [];
      }
      found.add(
        ImportRoot(
          id: id,
          path: path,
          accessible: accessible,
          freeSpace: switch (record['freeSpace']) {
            final int value when value >= 0 => value,
            _ => null,
          },
          folders: folders,
        ),
      );
    }
    return Ok(found);
  }

  @override
  ServiceResult<ItemRef> addExisting(
    AddCandidate candidate,
    AddChoices choices,
    UnmappedFolder folder,
  ) async {
    if (candidate.kind != MediaKind.artist) {
      throw ArgumentError.value(candidate.kind, 'kind', 'Folders hold artists');
    }
    final List<ImportRoot> roots;
    switch (await importRoots()) {
      case Ok(:final value):
        roots = value;
      case Err(:final error):
        return Err(error);
    }
    final root = roots.where((r) => r.id == choices.rootFolderId).firstOrNull;
    if (root == null) return const Err(Validation([]));
    if (!root.folders.any((f) => f.path == folder.path)) {
      return const Err(Conflict());
    }
    final JsonObject record;
    switch (await _record(candidate)) {
      case Ok(:final value):
        record = value;
      case Err(:final error):
        return Err(error);
    }
    if (optionalPositive(record, 'id') != null) return const Err(Conflict());
    final JsonObject artist;
    switch (await _newArtist(
      record,
      choices,
      search: choices.searchNow,
      path: folder.path,
    )) {
      case Ok(:final value):
        artist = value;
      case Err(:final error):
        return Err(error);
    }
    return switch (await _api.addArtist(artist, folderTaken: true)) {
      Ok(:final value) => Ok(_api.artistRef(value)),
      Err(:final error) => Err(error),
    };
  }

  @override
  ServiceResult<List<ImportList>> importLists() async {
    final List<JsonObject> records;
    switch (await _api.importLists()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        records = value;
    }
    final qualities = <int, String>{};
    final metadata = <int, String>{};
    if (records.isNotEmpty) {
      final (qualityAnswer, metadataAnswer) = await (
        _api.qualityProfiles(),
        _api.metadataProfiles(),
      ).wait;
      _named(qualityAnswer, qualities);
      _named(metadataAnswer, metadata);
    }
    try {
      return Ok([
        for (final record in records)
          ImportList(
            id: requireInt(record, 'id'),
            name: requireText(record, 'name'),
            implementation: optionalText(record, 'implementationName'),
            kind:
                ImportListKind.values.asNameMap()[record['listType']] ??
                ImportListKind.unknown,
            addsAutomatically: record['enableAutomaticAdd'] == true,
            searchesForMissing: record['shouldSearch'] == true,
            monitor: lidarrListMonitorOptions
                .where((option) => option.id == record['shouldMonitor'])
                .firstOrNull,
            rootFolder: optionalText(record, 'rootFolderPath'),
            qualityProfile: qualities[record['qualityProfileId']],
            metadataProfile: metadata[record['metadataProfileId']],
          ),
      ]);
    } on FormatException {
      return const Err(MalformedResponse());
    }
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

  ServiceResult<AddedItem> _add(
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

  ServiceResult<AddedItem> _addArtist(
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
      Ok(:final value) => Ok(AddedItem(_api.artistRef(value))),
      Err(:final error) => Err(error),
    };
  }

  ServiceResult<AddedItem> _addAlbum(
    JsonObject record,
    AddChoices choices,
  ) async {
    var artist = objectIn(record, 'artist');
    if (artist.isEmpty) return const Err(MalformedResponse());
    final foreignAlbumId = optionalText(record, 'foreignAlbumId');
    final foreignArtistId = optionalText(artist, 'foreignArtistId');
    var held = optionalPositive(artist, 'id') != null;
    if (!held &&
        choices.searchNow &&
        (foreignArtistId == null || foreignAlbumId == null)) {
      return const Err(MalformedResponse());
    }
    if (foreignArtistId != null) {
      switch (await _heldArtist(foreignArtistId)) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          if (value != null && !held) {
            artist = value;
            held = true;
          }
      }
    }
    if (!held) {
      switch (await _newArtist(
        artist,
        choices,
        search: choices.searchNow,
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
      'addOptions': <String, Object?>{'searchForNewAlbum': false},
    };
    final int id;
    switch (await _api.addAlbum(album)) {
      case Ok(:final value):
        id = value;
      case Err(:final error):
        if (error is! OutcomeUnknown || !held || !choices.searchNow) {
          return Err(error);
        }
        final found = await _albumId(foreignAlbumId);
        if (found == null) {
          return const Err(OutcomeUnknown(searchNotSent: true));
        }
        id = found;
    }
    final added = _api.albumRef(id);
    if (!held || !choices.searchNow) return Ok(AddedItem(added));
    return switch (await _api.searchAlbum(id)) {
      Ok() => Ok(AddedItem(added)),
      Err(:final error) => Ok(AddedItem(added, searchFailure: error)),
    };
  }

  ServiceResult<JsonObject?> _heldArtist(String foreignArtistId) async {
    final JsonObject artist;
    final int id;
    switch (await _api.artistsByMusicBrainzId(foreignArtistId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final found = value
            .where(
              (one) =>
                  one['foreignArtistId'] == foreignArtistId &&
                  optionalPositive(one, 'id') != null,
            )
            .firstOrNull;
        if (found == null) return const Ok(null);
        artist = found;
        id = requireInt(found, 'id');
    }
    if (artist['addOptions'] is! JsonObject) return Ok(artist);
    switch (await _api.commands()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        if (!value.any((command) => _scans(command, id))) return Ok(artist);
        final name = optionalText(artist, 'artistName') ?? '';
        return Err(
          NotReady(
            (context) =>
                LidarrLocalizations.of(context).albumAddWhileScanning(name),
          ),
        );
    }
  }

  Future<int?> _albumId(String? foreignAlbumId) async {
    if (foreignAlbumId == null) return null;
    if (await _api.albumsByMusicBrainzId(foreignAlbumId) case Ok(
      :final value,
    )) {
      for (final album in value) {
        if (album['foreignAlbumId'] != foreignAlbumId) continue;
        if (optionalPositive(album, 'id') case final id?) return id;
      }
    }
    return null;
  }

  ServiceResult<JsonObject> _newArtist(
    JsonObject record,
    AddChoices choices, {
    required bool search,
    List<String> albumsToMonitor = const [],
    String? path,
  }) async {
    final String rootFolder;
    switch (await _rootFolderPath(choices.rootFolderId)) {
      case Ok(:final value):
        rootFolder = value;
      case Err(:final error):
        return Err(error);
    }
    final onlyTheAlbum =
        albumsToMonitor.isNotEmpty && choices.monitorOptionId == 'none';
    return Ok({
      ...record,
      'rootFolderPath': rootFolder,
      'path': ?path,
      'qualityProfileId': choices.qualityProfileId,
      'metadataProfileId': ?choices.metadataProfileId,
      'tags': choices.tagIds.toList(),
      'monitorNewItems': ?(onlyTheAlbum ? 'none' : choices.monitorNewItemsId),
      'monitored': true,
      'addOptions': <String, Object?>{
        'monitor': onlyTheAlbum ? 'future' : choices.monitorOptionId,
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

void _named(
  Result<List<JsonObject>, ServiceFailure> answer,
  Map<int, String> into,
) {
  if (answer case Ok(:final value)) {
    for (final profile in value) {
      if (profile['id'] case final int id) {
        if (optionalText(profile, 'name') case final name?) into[id] = name;
      }
    }
  }
}

bool _scans(JsonObject command, int artistId) {
  if (!const {
        'RefreshArtist',
        'BulkRefreshArtist',
        'RescanFolders',
      }.contains(command['name']) ||
      !const {'queued', 'started'}.contains(command['status'])) {
    return false;
  }
  return switch (objectIn(command, 'body')['artistIds']) {
    final List<Object?> ids when ids.isNotEmpty => ids.contains(artistId),
    _ => true,
  };
}

String _trimmed(String path) {
  var end = path.length;
  while (end > 1 && (path[end - 1] == '/' || path[end - 1] == r'\')) {
    end--;
  }
  return path.substring(0, end);
}

String _listed(String root) => switch (root) {
  _ when root.endsWith('/') || root.endsWith(r'\') => root,
  _ when root.contains(r'\') => '$root\\',
  _ => '$root/',
};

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
