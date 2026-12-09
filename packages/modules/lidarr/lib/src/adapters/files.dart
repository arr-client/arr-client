library;

import 'package:core/core.dart';

import '../api/lidarr_api.dart';
import '../models/file_previews.dart';

enum FileJob { rename, retag }

enum TagScrub { off, on, unknown }

final class LidarrFiles {
  LidarrFiles(this._api);

  final LidarrApi _api;

  ServiceResult<List<RenameItem>> renamePreview(
    ItemRef artist, {
    ItemRef? album,
  }) async {
    final (artistId, albumId) = _scope(artist, album);
    switch (await _api.renamePreview(artistId, albumId: albumId)) {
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

  Future<TagScrub> tagScrub() async => switch (await _api.scrubsAudioTags()) {
    Ok(value: true) => TagScrub.on,
    Ok() => TagScrub.off,
    Err() => TagScrub.unknown,
  };

  ServiceResult<List<RetagItem>> retagPreview(
    ItemRef artist, {
    ItemRef? album,
  }) async {
    final (artistId, albumId) = _scope(artist, album);
    switch (await _api.retagPreview(artistId, albumId: albumId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        try {
          return Ok(readRetagPreview(value));
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }

  ServiceResult<List<FilePreview>> preview(
    FileJob job,
    ItemRef artist, {
    ItemRef? album,
  }) async => switch (job) {
    FileJob.rename => switch (await renamePreview(artist, album: album)) {
      Ok(:final value) => Ok(List<FilePreview>.of(value)),
      Err(:final error) => Err(error),
    },
    FileJob.retag => switch (await retagPreview(artist, album: album)) {
      Ok(:final value) => Ok(List<FilePreview>.of(value)),
      Err(:final error) => Err(error),
    },
  };

  ServiceResult<Command> run(FileJob job, ItemRef artist, List<int> fileIds) {
    final artistId = _scope(artist, null).$1;
    if (fileIds.isEmpty || fileIds.any((file) => file <= 0)) {
      throw ArgumentError.value(fileIds, 'fileIds', 'nothing to run on');
    }
    final target = {'artistId': artistId, 'files': fileIds};
    return switch (job) {
      FileJob.rename => _api.rename('RenameFiles', target),
      FileJob.retag => _api.shared.startCommand('RetagFiles', target),
    };
  }

  ServiceResult<void> allowed(FileJob job) async => switch (job) {
    FileJob.rename => await _api.renamingAllowed(),
    FileJob.retag => const Ok(null),
  };

  (int, int?) _scope(ItemRef artist, ItemRef? album) {
    if (artist.instanceId != _api.instanceId ||
        artist.kind != MediaKind.artist) {
      throw ArgumentError.value(artist.kind, 'kind', 'not an artist');
    }
    if (album != null &&
        (album.instanceId != _api.instanceId ||
            album.kind != MediaKind.album)) {
      throw ArgumentError.value(album.kind, 'kind', 'not an album');
    }
    return (artist.remoteId, album?.remoteId);
  }
}
