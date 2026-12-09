library;

import 'package:core/core.dart';

import '../api/sonarr_api.dart';
import '../models/json_fields.dart';
import 'monitor_options.dart';
import 'system.dart';

final class SonarrLibraryWrites {
  SonarrLibraryWrites(this._api, this._cache);

  final SonarrApi _api;
  final CacheScope _cache;

  ServiceResult<void> setMonitored(MediaTarget target, bool monitored) {
    final ref = target.item;
    final number = target.seasonNumber;
    if (ref.instanceId == _api.instanceId) {
      switch (ref.kind) {
        case MediaKind.series:
          return _forgettingGone(
            ref,
            _api.updateSeries(
              ref.remoteId,
              number == null
                  ? (series) => series['monitored'] = monitored
                  : (series) => _setSeason(series, number, monitored),
            ),
          );
        case MediaKind.episode when number == null:
          return _forgettingGone(
            ref,
            _api.monitorEpisodes([ref.remoteId], monitored: monitored),
          );
        default:
      }
    }
    throw _unsupported(ref);
  }

  ServiceResult<void> applyMonitorOption(ItemRef ref, String optionId) {
    final id = _seriesId(ref);
    if (!sonarrMonitorOptions.any((option) => option.id == optionId)) {
      throw ArgumentError.value(optionId, 'optionId', 'not an option');
    }
    return _forgettingGone(ref, _api.seasonPass(id, monitor: optionId));
  }

  ServiceResult<void> edit(ItemRef ref, ItemEdit changes) {
    final id = _seriesId(ref);
    return _forgettingGone(
      ref,
      _api.editSeries(
        id,
        ItemEdit(
          monitored: changes.monitored,
          qualityProfileId: changes.qualityProfileId,
          tagIds: changes.tagIds,
          seriesType: changes.seriesType,
          seasonFolder: changes.seasonFolder,
          monitorNewItems: changes.monitorNewItems,
        ),
      ),
    );
  }

  ServiceResult<void> bulkEdit(List<ItemRef> refs, BulkEdit changes) =>
      _api.editAllSeries(refs.map(_seriesId).toList(), changes);

  ServiceResult<void> delete(
    ItemRef ref, {
    required bool deleteFiles,
    required bool addImportExclusion,
  }) {
    final id = _seriesId(ref);
    return _delete(
      ref,
      _api.deleteSeries(
        id,
        deleteFiles: deleteFiles,
        addImportListExclusion: addImportExclusion,
      ),
    );
  }

  ServiceResult<void> bulkMonitoring(List<ItemRef> refs, String optionId) {
    final ids = _seriesIds(refs);
    if (!sonarrMonitorOptions.any((option) => option.id == optionId)) {
      throw ArgumentError.value(optionId, 'optionId', 'not an option');
    }
    return _api.seasonPassAll(ids, monitor: optionId);
  }

  ServiceResult<void> renamingAllowed() => _api.renamingAllowed();

  ServiceResult<void> bulkRename(List<ItemRef> refs) async {
    final started = await _api.rename('RenameSeries', {
      'seriesIds': _seriesIds(refs),
    });
    return switch (started) {
      Ok() => const Ok(null),
      Err(:final error) => Err(error),
    };
  }

  ServiceResult<void> bulkDelete(
    List<ItemRef> refs, {
    required bool deleteFiles,
    required bool addImportExclusion,
  }) async {
    final ids = _seriesIds(refs);
    final result = await _api.deleteAllSeries(
      ids,
      deleteFiles: deleteFiles,
      addImportListExclusion: addImportExclusion,
    );
    if (result is Ok) {
      for (final id in ids) {
        await _cache.remove(MediaKind.series, id);
      }
    }
    return result;
  }

  ServiceResult<void> deleteFile(MediaFile file) =>
      _api.deleteEpisodeFile(file.id);

  void _setSeason(JsonObject series, int number, bool monitored) {
    final season = asObjects(series['seasons']).firstWhere(
      (season) => season['seasonNumber'] == number,
      orElse: () => throw const FormatException('No such season'),
    );
    season['monitored'] = monitored;
  }

  List<int> _seriesIds(List<ItemRef> refs) {
    if (refs.isEmpty) {
      throw ArgumentError.value(refs, 'refs', 'nothing selected');
    }
    return [for (final ref in refs) _seriesId(ref)];
  }

  int _seriesId(ItemRef ref) =>
      ref.instanceId == _api.instanceId && ref.kind == MediaKind.series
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

final class SonarrCommandAdapter implements LibraryCommands {
  SonarrCommandAdapter(this._api);

  final SonarrApi _api;

  @override
  bool supports(CommandAction action, MediaTarget target) {
    if (target.item.instanceId != _api.instanceId) return false;
    return switch (target.item.kind) {
      MediaKind.series =>
        target.seasonNumber == null || action == CommandAction.search,
      MediaKind.episode =>
        target.seasonNumber == null && action == CommandAction.search,
      _ => false,
    };
  }

  @override
  ServiceResult<Command> search(List<MediaTarget> targets) {
    if (!targets.every((target) => supports(CommandAction.search, target))) {
      throw ArgumentError.value(targets, 'targets', 'cannot be searched');
    }
    if (targets.every((target) => target.item.kind == MediaKind.episode)) {
      return _api.shared.startCommand('EpisodeSearch', {
        'episodeIds': [for (final target in targets) target.item.remoteId],
      });
    }
    if (targets case [final target]) {
      final id = target.item.remoteId;
      return switch (target.seasonNumber) {
        final number? => _api.shared.startCommand('SeasonSearch', {
          'seriesId': id,
          'seasonNumber': number,
        }),
        null => _api.shared.startCommand('SeriesSearch', {'seriesId': id}),
      };
    }
    throw ArgumentError.value(targets, 'targets', 'not one search');
  }

  @override
  ServiceResult<Command> refresh(MediaTarget target) {
    _require(CommandAction.refresh, target);
    return _api.shared.startCommand('RefreshSeries', {
      'seriesIds': [target.item.remoteId],
    });
  }

  @override
  ServiceResult<Command> rescan(MediaTarget target) {
    _require(CommandAction.rescan, target);
    return _api.shared.startCommand('RescanSeries', {
      'seriesId': target.item.remoteId,
    });
  }

  @override
  ServiceResult<Command> commandStatus(int commandId) =>
      _api.shared.commandStatus(commandId);

  @override
  Set<LibraryCommand> get libraryCommands => LibraryCommand.values.toSet();

  @override
  ServiceResult<Command> startLibraryCommand(LibraryCommand command) =>
      switch (command) {
        LibraryCommand.refreshAll => _api.shared.startWholeLibraryCommand(
          'RefreshSeries',
        ),
        LibraryCommand.rssSync => _api.shared.startWholeLibraryCommand(
          'RssSync',
        ),
        LibraryCommand.searchMissing => _api.shared.startWholeLibraryCommand(
          'MissingEpisodeSearch',
          {'monitored': true},
        ),
      };

  @override
  ServiceResult<Map<LibraryCommand, ServerTask>>
  runningLibraryCommands() async =>
      switch (await SonarrSystemAdapter(_api).tasks()) {
        Ok(:final value) => Ok({
          for (final task in value)
            if (task.isRunning) ?_named[task.name]: task,
        }),
        Err(:final error) => Err(error),
      };

  @override
  ServiceResult<int> missingCount() => _api.missingCount();

  static const _named = {
    'RefreshSeries': LibraryCommand.refreshAll,
    'RssSync': LibraryCommand.rssSync,
    'MissingEpisodeSearch': LibraryCommand.searchMissing,
  };

  void _require(CommandAction action, MediaTarget target) {
    if (!supports(action, target)) throw _unsupported(target.item);
  }
}

final class SonarrReleaseAdapter implements ReleaseControls {
  SonarrReleaseAdapter(this._api);

  final SonarrApi _api;

  @override
  ServiceResult<List<Release>> releases(MediaTarget target) {
    final ref = target.item;
    if (ref.instanceId == _api.instanceId) {
      switch ((ref.kind, target.seasonNumber)) {
        case (MediaKind.episode, null):
          return _api.shared.releases({'episodeId': ref.remoteId}, flags: true);
        case (MediaKind.series, final number?):
          return _api.shared.releases({
            'seriesId': ref.remoteId,
            'seasonNumber': number,
          }, flags: true);
        default:
      }
    }
    throw _unsupported(ref);
  }

  @override
  ServiceResult<void> grab(Release release) => _api.shared.grab(release);

  @override
  ServiceResult<void> grabAs(Release release, ReleaseMatch match) {
    if (match.episodeIds.isEmpty) throw ArgumentError.value(match, 'match');
    final quality = release.rawJson['quality'];
    final languages = release.rawJson['languages'];
    if (quality is! Map<String, Object?> || languages is! List<Object?>) {
      throw ArgumentError.value(release, 'release');
    }
    return _api.shared.grabAs(release, {
      'seriesId': match.seriesId,
      'episodeIds': match.episodeIds,
      'quality': quality,
      'languages': languages,
      'shouldOverride': true,
    });
  }
}

ArgumentError _unsupported(ItemRef ref) =>
    ArgumentError.value(ref.kind, 'kind', 'not a target of this operation');
