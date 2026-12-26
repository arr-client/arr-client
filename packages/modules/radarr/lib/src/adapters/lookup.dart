import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import '../api/radarr_api.dart';
import '../l10n/generated/radarr_localizations.dart';
import '../models/json_fields.dart';
import '../models/movie_record.dart';

const _monitorNone = 'none';
const _monitorOptions = [
  MonitorOption(id: 'movieOnly', label: _movieOnlyLabel),
  MonitorOption(id: 'movieAndCollection', label: _movieAndCollectionLabel),
  MonitorOption(id: _monitorNone, label: _noneLabel),
];

String _movieOnlyLabel(BuildContext context) =>
    RadarrLocalizations.of(context).monitorMovieOnly;

String _movieAndCollectionLabel(BuildContext context) =>
    RadarrLocalizations.of(context).monitorMovieAndCollection;

String _noneLabel(BuildContext context) =>
    RadarrLocalizations.of(context).monitorNone;

const _existsCode = 'MovieExistsValidator';
const _pathCode = 'MoviePathValidator';

final class RadarrLookupAdapter
    implements ExistingImport, ImportLists, ImportListMovies {
  RadarrLookupAdapter(this._api, this._instanceId);

  final RadarrApi _api;
  final String _instanceId;

  @override
  Set<MediaKind> get itemKinds => const {MediaKind.movie};

  @override
  ServiceResult<List<AddCandidate>> lookup(String term) async {
    if (term.trim().isEmpty) return const Ok([]);
    switch (await _api.lookup(term)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        try {
          return Ok([
            for (final record in value)
              readCandidate(record, instanceId: _instanceId),
          ]);
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }

  @override
  ServiceResult<AddCandidate> find(AddCandidate candidate) async {
    _checkKind(candidate.kind);
    switch (await _lookupAgain(candidate)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        try {
          return Ok(readCandidate(value, instanceId: _instanceId));
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }

  @override
  ServiceResult<AddOptions> addOptions(MediaKind kind) async {
    _checkKind(kind);
    return switch (await _api.options()) {
      Ok(:final value) => Ok(
        AddOptions(serverOptions: value, monitorOptions: _monitorOptions),
      ),
      Err(:final error) => Err(error),
    };
  }

  @override
  ServiceResult<ItemRef> add(AddCandidate candidate, AddChoices choices) async {
    _checkKind(candidate.kind);
    final JsonObject record;
    switch (await _record(candidate)) {
      case Ok(:final value):
        record = value;
      case Err(:final error):
        return Err(error);
    }
    if (libraryId(record) != null) return const Err(Conflict());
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
  ServiceResult<ItemRef> addExisting(
    AddCandidate candidate,
    AddChoices choices,
    UnmappedFolder folder,
  ) async {
    _checkKind(candidate.kind);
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
    if (libraryId(record) != null) return const Err(Conflict());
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
                  if (folder is JsonObject) _folder(folder),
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
    final movie = <String, Object?>{
      ...record,
      'rootFolderPath': rootFolder,
      'path': ?path,
      'qualityProfileId': choices.qualityProfileId,
      'tags': choices.tagIds.toList(),
      'minimumAvailability': switch (choices.minimumAvailability) {
        null || MinimumAvailability.unknown => MinimumAvailability.released,
        final chosen => chosen,
      }.name,
      'monitored': choices.monitorOptionId != _monitorNone,
      'addOptions': {
        'monitor': choices.monitorOptionId,
        'searchForMovie': choices.searchNow,
      },
    };
    return switch (await _api.addMovie(movie)) {
      Ok(:final value) => _added(value),
      Err(:final error) => Err(
        _alreadyExists(error, folderTaken: path != null)
            ? const Conflict()
            : error.failure,
      ),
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
    final names = <int, String>{};
    if (records.isNotEmpty) {
      if (await _api.qualityProfiles() case Ok(:final value)) {
        for (final profile in value) {
          if (profile['id'] case final int id) {
            if (optionalText(profile, 'name') case final name?) {
              names[id] = name;
            }
          }
        }
      }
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
            enabled: record['enabled'] == true,
            addsAutomatically: record['enableAuto'] == true,
            searchesForMissing: record['searchOnAdd'] == true,
            monitor: _monitorOptions
                .where((option) => option.id == record['monitor'])
                .firstOrNull,
            rootFolder: optionalText(record, 'rootFolderPath'),
            qualityProfile: names[record['qualityProfileId']],
          ),
      ]);
    } on FormatException {
      return const Err(MalformedResponse());
    }
  }

  @override
  ServiceResult<ImportListMovieShelf> importListMovies() async {
    final List<JsonObject> records;
    switch (await _api.importListMovies()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        records = value;
    }
    final seen = <int>{};
    final movies = <AddCandidate>[];
    var inLibrary = 0;
    try {
      for (final record in records) {
        final candidate = readCandidate(record, instanceId: _instanceId);
        final tmdbId = candidate.externalIds.tmdbId;
        if (tmdbId == null || record['isExcluded'] == true) continue;
        if (!seen.add(tmdbId)) continue;
        if (record['isExisting'] == true || libraryId(record) != null) {
          inLibrary++;
          continue;
        }
        movies.add(
          AddCandidate(
            kind: candidate.kind,
            title: candidate.title,
            externalIds: candidate.externalIds,
            year: candidate.year,
            overview: candidate.overview,
            images: candidate.images,
            facts: candidate.facts,
          ),
        );
      }
    } on FormatException {
      return const Err(MalformedResponse());
    }
    return Ok(ImportListMovieShelf(movies: movies, inLibrary: inLibrary));
  }

  ServiceResult<JsonObject> _record(AddCandidate candidate) async {
    if (candidate.sourceByInstance[_instanceId] case final own?) return Ok(own);
    return _lookupAgain(candidate);
  }

  ServiceResult<JsonObject> _lookupAgain(AddCandidate candidate) async {
    final tmdbId = candidate.externalIds.tmdbId;
    if (tmdbId == null) return const Err(NotFound());
    switch (await _api.lookup('tmdb:$tmdbId')) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        for (final record in value) {
          if (record['tmdbId'] == tmdbId) return Ok(record);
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
          return switch (folder['path']) {
            final String path when path.isNotEmpty => Ok(path),
            _ => const Err(MalformedResponse()),
          };
        }
        return const Err(Validation([]));
    }
  }

  Result<ItemRef, ServiceFailure> _added(ServiceResponse response) {
    Object? movie;
    try {
      movie = jsonDecode(response.text);
    } on FormatException {
      movie = null;
    }
    final id = movie is JsonObject ? libraryId(movie) : null;
    if (id == null) return const Err(OutcomeUnknown());
    return Ok(
      ItemRef(instanceId: _instanceId, kind: MediaKind.movie, remoteId: id),
    );
  }

  static bool _alreadyExists(HttpError error, {required bool folderTaken}) {
    final response = error.response;
    if (error.failure is! Validation || response == null) return false;
    final Object? reasons;
    try {
      reasons = jsonDecode(response.text);
    } on FormatException {
      return false;
    }
    return reasons is List<Object?> &&
        reasons.any(
          (reason) => switch (reason) {
            {'errorCode': _existsCode} => true,
            {'errorCode': _pathCode} => folderTaken,
            _ => false,
          },
        );
  }

  static void _checkKind(MediaKind kind) {
    if (kind != MediaKind.movie) {
      throw ArgumentError.value(kind, 'kind', 'Radarr adds movies only');
    }
  }
}
