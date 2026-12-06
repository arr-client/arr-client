library;

import 'package:core/core.dart';

import '../api/sonarr_api.dart';
import '../models/json_fields.dart';
import '../models/media_record.dart';
import '../models/series_record.dart' show readSeriesType;
import 'monitor_options.dart';

final class SonarrLookupAdapter implements ExistingImport, ImportLists {
  SonarrLookupAdapter(this._api);

  final SonarrApi _api;

  @override
  Set<MediaKind> get itemKinds => const {MediaKind.series};

  @override
  ServiceResult<List<AddCandidate>> lookup(String term) async {
    if (term.trim().isEmpty) return const Ok([]);
    switch (await _api.lookup(term)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        try {
          return Ok(value.map(_candidate).toList());
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }

  @override
  ServiceResult<AddCandidate> find(AddCandidate candidate) {
    _requireSeries(candidate.kind);
    return _find(candidate);
  }

  @override
  ServiceResult<AddOptions> addOptions(MediaKind kind) {
    _requireSeries(kind);
    return _addOptions();
  }

  @override
  ServiceResult<ItemRef> add(AddCandidate candidate, AddChoices choices) {
    _requireSeries(candidate.kind);
    return _add(candidate, choices);
  }

  ServiceResult<AddCandidate> _find(AddCandidate candidate) async {
    switch (await _lookupAgain(candidate)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        try {
          return Ok(_candidate(value));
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
            monitorOptions: sonarrMonitorOptions,
            monitorNewItemsOptions: sonarrMonitorNewItemsOptions,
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

    final String rootFolder;
    switch (await _rootFolderPath(choices.rootFolderId)) {
      case Ok(:final value):
        rootFolder = value;
      case Err(:final error):
        return Err(error);
    }
    return _post(record, rootFolder, choices);
  }

  @override
  ServiceResult<List<ImportRoot>> importRoots() async =>
      switch (await _api.rootFolders()) {
        Err(:final error) => Err(error),
        Ok(:final value) => _roots(value),
      };

  @override
  ServiceResult<List<ImportList>> importLists() async =>
      switch (await _api.importLists()) {
        Err(:final error) => Err(error),
        Ok(:final value) => _lists(value),
      };

  Result<List<ImportList>, ServiceFailure> _lists(List<JsonObject> records) {
    try {
      return Ok([for (final record in records) _list(record)]);
    } on FormatException {
      return const Err(MalformedResponse());
    }
  }

  ImportList _list(JsonObject record) => ImportList(
    id: requireInt(record, 'id'),
    name: requireText(record, 'name'),
    implementation: optionalText(record, 'implementationName'),
    kind:
        ImportListKind.values.asNameMap()[record['listType']] ??
        ImportListKind.unknown,
    addsAutomatically: record['enableAutomaticAdd'] == true,
    searchesForMissing: record['searchForMissingEpisodes'] == true,
    seasonFolders: record['seasonFolder'] == true,
    seriesType: readSeriesType(record['seriesType']),
    monitor: sonarrMonitorOptions
        .where((option) => option.id == record['shouldMonitor'])
        .firstOrNull,
    rootFolder: optionalText(record, 'rootFolderPath'),
  );

  @override
  ServiceResult<ItemRef> addExisting(
    AddCandidate candidate,
    AddChoices choices,
    UnmappedFolder folder,
  ) {
    _requireSeries(candidate.kind);
    return _addExisting(candidate, choices, folder);
  }

  ServiceResult<ItemRef> _addExisting(
    AddCandidate candidate,
    AddChoices choices,
    UnmappedFolder folder,
  ) async {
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
    return _post(record, root.path, choices, path: folder.path);
  }

  Result<List<ImportRoot>, ServiceFailure> _roots(List<JsonObject> records) {
    try {
      return Ok([
        for (final record in records)
          ImportRoot(
            id: requireInt(record, 'id'),
            path: requireText(record, 'path'),
            accessible: record['accessible'] != false,
            freeSpace: switch (record['freeSpace']) {
              final int value when value >= 0 => value,
              _ => null,
            },
            folders: switch (record['unmappedFolders']) {
              final List<Object?> list => [
                for (final folder in list)
                  if (folder is Map<String, Object?>) _folder(folder),
              ],
              _ => const [],
            },
          ),
      ]);
    } on FormatException {
      return const Err(MalformedResponse());
    }
  }

  UnmappedFolder _folder(JsonObject record) => UnmappedFolder(
    name: requireText(record, 'name'),
    path: requireText(record, 'path'),
    relativePath: optionalText(record, 'relativePath') ?? '',
  );

  ServiceResult<ItemRef> _post(
    JsonObject record,
    String rootFolder,
    AddChoices choices, {
    String? path,
  }) async {
    final series = <String, Object?>{
      ...record,
      'rootFolderPath': rootFolder,
      'path': ?path,
      'qualityProfileId': choices.qualityProfileId,
      if (choices.seriesType case final type? when type != SeriesType.unknown)
        'seriesType': type.name,
      'seasonFolder': choices.seasonFolder ?? true,
      'tags': choices.tagIds.toList(),
      'monitorNewItems': ?choices.monitorNewItemsId,
      'monitored': true,
      'addOptions': <String, Object?>{
        'monitor': choices.monitorOptionId,
        'searchForMissingEpisodes': choices.searchNow,
        'searchForCutoffUnmetEpisodes': choices.searchForCutoffUnmet,
      },
    };
    return switch (await _api.addSeries(series)) {
      Ok(:final value) => Ok(_api.seriesRef(value)),
      Err(:final error) => Err(error),
    };
  }

  ServiceResult<JsonObject> _record(AddCandidate candidate) async {
    final own = candidate.sourceByInstance[_api.instanceId];
    if (own != null) return Ok(own);
    return _lookupAgain(candidate);
  }

  ServiceResult<JsonObject> _lookupAgain(AddCandidate candidate) async {
    final tvdbId = candidate.externalIds.tvdbId;
    if (tvdbId == null) return const Err(NotFound());
    switch (await _api.lookup('tvdb:$tvdbId')) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        for (final record in value) {
          if (record['tvdbId'] == tvdbId) return Ok(record);
        }
        return const Err(NotFound());
    }
  }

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

  AddCandidate _candidate(JsonObject record) {
    final id = optionalPositive(record, 'id');
    return AddCandidate(
      kind: MediaKind.series,
      title: requireText(record, 'title'),
      externalIds: ExternalIds(
        tvdbId: optionalPositive(record, 'tvdbId'),
        tmdbId: optionalPositive(record, 'tmdbId'),
        imdbId: optionalText(record, 'imdbId'),
      ),
      year: optionalPositive(record, 'year'),
      overview: optionalText(record, 'overview'),
      images: readImages(record['images']),
      existingRefs: [if (id != null) _api.seriesRef(id)],
      sourceByInstance: {_api.instanceId: record},
      facts: _facts(record),
    );
  }

  CandidateFacts _facts(JsonObject record) {
    final tvdbId = optionalPositive(record, 'tvdbId');
    final seasons = switch (record['seasons']) {
      final List<Object?> list => list.whereType<Map<String, Object?>>().where(
        (season) => switch (season['seasonNumber']) {
          final int number => number > 0,
          _ => false,
        },
      ),
      _ => null,
    };
    final statistics = record['statistics'];
    final counted = statistics is Map<String, Object?>
        ? optionalPositive(statistics, 'seasonCount')
        : null;
    final ratings = record['ratings'];
    final rating = ratings is Map<String, Object?>
        ? optionalNumber(ratings, 'value')
        : null;
    return CandidateFacts(
      network: optionalText(record, 'network'),
      seasonCount: counted ?? seasons?.length,
      genres: switch (record['genres']) {
        final List<Object?> list => [
          for (final genre in list)
            if (genre is String && genre.trim().isNotEmpty) genre,
        ],
        _ => const [],
      },
      status:
          SeriesStatus.values.asNameMap()[record['status']] ??
          SeriesStatus.unknown,
      rating: rating != null && rating > 0 ? rating.toDouble() : null,
      infoUrl: tvdbId == null
          ? null
          : Uri.https('www.thetvdb.com', '/', {
              'tvdbid': '$tvdbId',
              'tab': 'series',
            }),
    );
  }
}

void _requireSeries(MediaKind kind) {
  if (kind != MediaKind.series) {
    throw ArgumentError.value(kind, 'kind', 'Sonarr adds series only');
  }
}
