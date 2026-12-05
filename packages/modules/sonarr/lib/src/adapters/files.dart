library;

import 'package:core/core.dart';

import '../api/sonarr_api.dart';
import '../models/series_file.dart';

final class SonarrFiles {
  SonarrFiles(this._api);

  final SonarrApi _api;

  ServiceResult<List<SeriesFile>> read(ItemRef series) async {
    if (series.instanceId != _api.instanceId ||
        series.kind != MediaKind.series) {
      throw ArgumentError.value(series.kind, 'kind', 'not a series');
    }
    switch (await _api.episodeFiles(series.remoteId)) {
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
}
