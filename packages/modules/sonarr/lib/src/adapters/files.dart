library;

import 'package:core/core.dart';

import '../api/sonarr_api.dart';
import '../models/rename_preview.dart';
import '../models/series_file.dart';

final class SonarrFiles {
  SonarrFiles(this._api);

  final SonarrApi _api;

  ServiceResult<List<SeriesFile>> read(ItemRef series) async {
    switch (await _api.episodeFiles(_seriesId(series))) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        try {
          return Ok([for (final record in value) readSeriesFile(record)]);
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }

  ServiceResult<void> renamingAllowed() => _api.renamingAllowed();

  ServiceResult<List<RenameItem>> renamePreview(
    ItemRef series, {
    int? season,
  }) async {
    final id = _seriesId(series);
    switch (await _api.renamePreview(id, seasonNumber: season)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        try {
          return Ok(readRenamePreview(value));
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }

  ServiceResult<Command> renameFiles(ItemRef series, List<int> fileIds) {
    final id = _seriesId(series);
    if (fileIds.isEmpty || fileIds.any((file) => file <= 0)) {
      throw ArgumentError.value(fileIds, 'fileIds', 'nothing to rename');
    }
    return _api.rename('RenameFiles', {'seriesId': id, 'files': fileIds});
  }

  ServiceResult<Command> renameSeries(List<ItemRef> series) {
    if (series.isEmpty) {
      throw ArgumentError.value(series, 'series', 'nothing to rename');
    }
    return _api.rename('RenameSeries', {
      'seriesIds': [for (final ref in series) _seriesId(ref)],
    });
  }

  ServiceResult<FileChoices> choices() async {
    final List<JsonObject> definitions;
    switch (await _api.qualityDefinitions()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        definitions = value;
    }
    switch (await _api.languages()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        return Ok(readFileChoices(definitions, value));
    }
  }

  ServiceResult<void> edit(List<SeriesFile> files, FileChange change) {
    if (files.isEmpty || change.isEmpty) {
      throw ArgumentError.value(files, 'files', 'nothing to change');
    }
    return _api.editEpisodeFiles(fileChanges(files, change));
  }

  ServiceResult<void> delete(List<SeriesFile> files) {
    if (files.isEmpty) {
      throw ArgumentError.value(files, 'files', 'nothing to delete');
    }
    return _api.deleteEpisodeFiles([for (final file in files) file.id]);
  }

  int _seriesId(ItemRef series) {
    if (series.instanceId != _api.instanceId ||
        series.kind != MediaKind.series) {
      throw ArgumentError.value(series.kind, 'kind', 'not a series');
    }
    return series.remoteId;
  }
}
