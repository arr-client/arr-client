library;

import 'package:core/core.dart';

import '../api/lidarr_api.dart';
import '../models/json_fields.dart';
import '../models/library_record.dart';
import '../models/quality_choice.dart';

final class LidarrAlbumEditor {
  LidarrAlbumEditor(this._api);

  final LidarrApi _api;

  ServiceResult<List<QualityChoice>> qualities() async {
    switch (await _api.qualityDefinitions()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final choices = readQualityChoices(value);
        return choices.isEmpty ? const Err(MalformedResponse()) : Ok(choices);
    }
  }

  ServiceResult<void> setQuality(
    ItemRef album,
    MediaFile file,
    QualityChoice choice,
  ) async {
    final albumId = _albumId(album);
    final List<JsonObject> files;
    switch (await _api.albumFiles(albumId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        files = value;
    }
    final record = files.where((now) => now['id'] == file.id).firstOrNull;
    if (record == null) return const Err(Conflict());
    final quality = objectIn(record, 'quality');
    if (record['path'] != file.path ||
        objectIn(quality, 'quality')['id'] != file.quality?.id) {
      return const Err(Conflict());
    }
    return _api.setTrackFileQuality(file.id, {
      'quality': choice.definition,
      'revision': ?quality['revision'],
    });
  }

  ServiceResult<void> setEdition(
    ItemRef album, {
    required int editionId,
    required int? currentId,
    required bool switchesEditions,
  }) async {
    final albumId = _albumId(album);
    final JsonObject record;
    switch (await _api.album(albumId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        record = value;
    }
    final editions = readEditions(record);
    final now = editions.where((edition) => edition.monitored).firstOrNull?.id;
    if (record['id'] != albumId ||
        now != currentId ||
        !editions.any((edition) => edition.id == editionId)) {
      return const Err(Conflict());
    }
    return _api.updateAlbum(albumId, {
      ...record,
      'anyReleaseOk': switchesEditions,
      'releases': [
        for (final release in record['releases']! as List<Object?>)
          if (release is JsonObject)
            {...release, 'monitored': release['id'] == editionId}
          else
            release,
      ],
    });
  }

  int _albumId(ItemRef album) =>
      album.instanceId == _api.instanceId && album.kind == MediaKind.album
      ? album.remoteId
      : throw ArgumentError.value(album.kind, 'kind', 'not an album');
}
