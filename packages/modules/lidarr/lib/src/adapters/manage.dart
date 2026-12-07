library;

import 'package:core/core.dart';

import '../api/lidarr_api.dart';
import '../models/json_fields.dart';
import 'monitor_options.dart';

final class LidarrLibraryWrites {
  LidarrLibraryWrites(this._api, this._cache);

  final LidarrApi _api;
  final CacheScope _cache;

  ServiceResult<void> setMonitored(MediaTarget target, bool monitored) {
    final ref = target.item;
    if (ref.instanceId == _api.instanceId && target.seasonNumber == null) {
      switch (ref.kind) {
        case MediaKind.artist:
          return _forgettingGone(
            ref,
            _api.shared.edit(
              'artist/${ref.remoteId}',
              ItemEdit(monitored: monitored),
            ),
          );
        case MediaKind.album:
          return _api.monitorAlbums([ref.remoteId], monitored: monitored);
        default:
      }
    }
    throw _unsupported(ref);
  }

  ServiceResult<void> applyMonitorOption(ItemRef ref, String optionId) {
    final id = _artistId(ref);
    if (!lidarrMonitorOptions.any((option) => option.id == optionId)) {
      throw ArgumentError.value(optionId, 'optionId', 'not an option');
    }
    return _forgettingGone(ref, _api.albumStudio(id, monitor: optionId));
  }

  ServiceResult<void> edit(ItemRef ref, ItemEdit changes) {
    final isArtist = _isArtist(ref);
    return _forgettingGone(
      ref,
      _api.shared.edit(
        _path(ref),
        ItemEdit(
          monitored: changes.monitored,
          qualityProfileId: isArtist ? changes.qualityProfileId : null,
          metadataProfileId: isArtist ? changes.metadataProfileId : null,
          tagIds: isArtist ? changes.tagIds : null,
          monitorNewItems: isArtist ? changes.monitorNewItems : null,
        ),
      ),
    );
  }

  ServiceResult<void> bulkEdit(List<ItemRef> refs, BulkEdit changes) =>
      _api.shared.bulkEdit(
        'artist/editor',
        idsField: 'artistIds',
        ids: refs.map(_artistId).toList(),
        changes: changes,
      );

  ServiceResult<void> delete(
    ItemRef ref, {
    required bool deleteFiles,
    required bool addImportExclusion,
  }) {
    final path = _path(ref);
    return _delete(
      ref,
      _api.delete(
        path,
        deleteFiles: deleteFiles,
        addImportListExclusion: addImportExclusion,
      ),
    );
  }

  ServiceResult<void> deleteFile(MediaFile file) =>
      _api.deleteTrackFile(file.id);

  bool _isArtist(ItemRef ref) {
    if (ref.instanceId == _api.instanceId) {
      if (ref.kind == MediaKind.artist) return true;
      if (ref.kind == MediaKind.album) return false;
    }
    throw _unsupported(ref);
  }

  String _path(ItemRef ref) =>
      '${_isArtist(ref) ? 'artist' : 'album'}/${ref.remoteId}';

  int _artistId(ItemRef ref) =>
      ref.instanceId == _api.instanceId && ref.kind == MediaKind.artist
      ? ref.remoteId
      : throw _unsupported(ref);

  ServiceResult<void> _delete(ItemRef ref, ServiceResult<void> write) async {
    final result = await _forgettingGone(ref, write);
    if (result is Ok) await _cache.remove(ref.kind, ref.remoteId);
    return result;
  }

  ServiceResult<void> _forgettingGone(
    ItemRef ref,
    ServiceResult<void> write,
  ) async {
    final result = await write;
    if (result case Err(error: NotFound())) {
      await _cache.remove(ref.kind, ref.remoteId);
    }
    return result;
  }
}

final class LidarrCommandAdapter implements CommandProvider {
  LidarrCommandAdapter(this._api);

  final LidarrApi _api;

  @override
  bool supports(CommandAction action, MediaTarget target) {
    if (target.item.instanceId != _api.instanceId ||
        target.seasonNumber != null) {
      return false;
    }
    return switch (target.item.kind) {
      MediaKind.artist => true,
      MediaKind.album => action != CommandAction.rescan,
      _ => false,
    };
  }

  @override
  ServiceResult<Command> search(List<MediaTarget> targets) {
    if (!targets.every((target) => supports(CommandAction.search, target))) {
      throw ArgumentError.value(targets, 'targets', 'cannot be searched');
    }
    if (targets.every((target) => target.item.kind == MediaKind.album)) {
      return _api.shared.startCommand('AlbumSearch', {
        'albumIds': [for (final target in targets) target.item.remoteId],
      });
    }
    if (targets case [final target]) {
      return _api.shared.startCommand('ArtistSearch', {
        'artistId': target.item.remoteId,
      });
    }
    throw ArgumentError.value(targets, 'targets', 'not one search');
  }

  @override
  ServiceResult<Command> refresh(MediaTarget target) {
    _require(CommandAction.refresh, target);
    final id = target.item.remoteId;
    return target.item.kind == MediaKind.artist
        ? _api.shared.startCommand('RefreshArtist', {
            'artistIds': [id],
          })
        : _api.shared.startCommand('RefreshAlbum', {'albumId': id});
  }

  @override
  ServiceResult<Command> rescan(MediaTarget target) {
    _require(CommandAction.rescan, target);
    return _rescan(target.item.remoteId);
  }

  @override
  ServiceResult<Command> commandStatus(int commandId) =>
      _api.shared.commandStatus(commandId);

  ServiceResult<Command> _rescan(int artistId) async {
    final String folder;
    switch (await _api.artist(artistId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final path = optionalText(value, 'path');
        if (path == null) return const Err(MalformedResponse());
        folder = path;
    }
    return _api.shared.startCommand('RescanFolders', {
      'folders': [folder],
      'artistIds': [artistId],
      'addNewArtists': false,
    });
  }

  void _require(CommandAction action, MediaTarget target) {
    if (!supports(action, target)) throw _unsupported(target.item);
  }
}

final class LidarrReleaseAdapter implements ReleaseProvider {
  LidarrReleaseAdapter(this._api);

  final LidarrApi _api;

  @override
  ServiceResult<List<Release>> releases(MediaTarget target) {
    final ref = target.item;
    if (ref.instanceId == _api.instanceId && target.seasonNumber == null) {
      switch (ref.kind) {
        case MediaKind.album:
          return _api.shared.releases({'albumId': ref.remoteId});
        case MediaKind.artist:
          return _api.shared.releases({'artistId': ref.remoteId});
        default:
      }
    }
    throw _unsupported(ref);
  }

  @override
  ServiceResult<void> grab(Release release) => _api.shared.grab(release);
}

ArgumentError _unsupported(ItemRef ref) =>
    ArgumentError.value(ref.kind, 'kind', 'not a target of this operation');
