library;

import 'package:core/core.dart';

import '../api/radarr_api.dart';
import '../models/collection_record.dart';
import '../models/file_change.dart';
import '../models/rename_preview.dart';

final class RadarrFiles {
  RadarrFiles(this._api, this._instanceId);

  final RadarrApi _api;

  final String _instanceId;

  ServiceResult<void> renamingAllowed() => _api.renamingAllowed();

  ServiceResult<List<RenameItem>> renamePreview(ItemRef movie) async {
    final id = _movieId(movie);
    switch (await _api.renamePreview(id)) {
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

  ServiceResult<Command> renameFiles(ItemRef movie, List<int> fileIds) {
    final id = _movieId(movie);
    if (fileIds.isEmpty || fileIds.any((file) => file <= 0)) {
      throw ArgumentError.value(fileIds, 'fileIds', 'nothing to rename');
    }
    return _api.rename('RenameFiles', {'movieId': id, 'files': fileIds});
  }

  ServiceResult<List<ExtraFile>> extraFiles(ItemRef movie) async {
    switch (await _api.extraFiles(_movieId(movie))) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        try {
          return Ok(readExtraFiles(value));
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

  ServiceResult<void> edit(MediaFile file, FileChange change) {
    if (change.isEmpty) {
      throw ArgumentError.value(change, 'change', 'nothing to change');
    }
    return _api.editMovieFile(fileChange(file, change));
  }

  int _movieId(ItemRef movie) {
    if (movie.instanceId != _instanceId || movie.kind != MediaKind.movie) {
      throw ArgumentError.value(movie.kind, 'kind', 'not a movie');
    }
    return movie.remoteId;
  }
}
