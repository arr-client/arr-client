import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import '../api/radarr_api.dart';
import '../l10n/generated/radarr_localizations.dart';
import 'system.dart';

const _monitoredId = 'monitored';
const _unmonitoredId = 'unmonitored';

const _bulkMonitorOptions = [
  MonitorOption(
    id: _monitoredId,
    label: _monitoredLabel,
    description: _monitoredDescription,
  ),
  MonitorOption(
    id: _unmonitoredId,
    label: _unmonitoredLabel,
    description: _unmonitoredDescription,
  ),
];

String _monitoredLabel(BuildContext context) =>
    RadarrLocalizations.of(context).bulkMonitoredLabel;

String _monitoredDescription(BuildContext context) =>
    RadarrLocalizations.of(context).bulkMonitoredDescription;

String _unmonitoredLabel(BuildContext context) =>
    RadarrLocalizations.of(context).bulkUnmonitoredLabel;

String _unmonitoredDescription(BuildContext context) =>
    RadarrLocalizations.of(context).bulkUnmonitoredDescription;

mixin RadarrLibraryWrites implements RenameGated {
  RadarrApi get api;

  InstanceContext get context;

  @override
  ServiceResult<void> setMonitored(MediaTarget target, bool monitored) async =>
      _isMovieTarget(target, context.instance.id)
      ? await edit(target.item, ItemEdit(monitored: monitored))
      : const Err(Validation([]));

  @override
  ServiceResult<void> applyMonitorOption(ItemRef ref, String optionId) async =>
      const Err(Validation([]));

  @override
  ServiceResult<void> edit(ItemRef ref, ItemEdit changes) async =>
      _isMovie(ref, context.instance.id)
      ? await _forgettingGone(
          ref,
          api.shared.edit('movie/${ref.remoteId}', changes),
        )
      : const Err(Validation([]));

  @override
  ServiceResult<void> bulkEdit(List<ItemRef> refs, BulkEdit changes) async =>
      refs.every((ref) => _isMovie(ref, context.instance.id))
      ? await api.shared.bulkEdit(
          'movie/editor',
          idsField: 'movieIds',
          ids: [for (final ref in refs) ref.remoteId],
          changes: changes,
        )
      : const Err(Validation([]));

  @override
  List<MonitorOption> get bulkMonitorOptions => _bulkMonitorOptions;

  @override
  ServiceResult<void> bulkMonitoring(
    List<ItemRef> refs,
    String optionId,
  ) async {
    final monitored = switch (optionId) {
      _monitoredId => true,
      _unmonitoredId => false,
      _ => throw ArgumentError.value(optionId, 'optionId', 'not an option'),
    };
    return _ownMovies(refs)
        ? await api.shared.bulkEdit(
            'movie/editor',
            idsField: 'movieIds',
            ids: [for (final ref in refs) ref.remoteId],
            changes: BulkEdit(monitored: monitored),
          )
        : const Err(Validation([]));
  }

  @override
  ServiceResult<void> renamingAllowed() => api.renamingAllowed();

  @override
  ServiceResult<void> bulkRename(List<ItemRef> refs) async {
    if (!_ownMovies(refs)) return const Err(Validation([]));
    return switch (await api.rename('RenameMovie', {
      'movieIds': [for (final ref in refs) ref.remoteId],
    })) {
      Ok() => const Ok(null),
      Err(:final error) => Err(error),
    };
  }

  @override
  ServiceResult<void> bulkDelete(
    List<ItemRef> refs, {
    required bool deleteFiles,
    required bool addImportExclusion,
  }) async {
    if (!_ownMovies(refs)) return const Err(Validation([]));
    final ids = [for (final ref in refs) ref.remoteId];
    final deleted = await api.deleteMovies(
      ids,
      deleteFiles: deleteFiles,
      addImportExclusion: addImportExclusion,
    );
    if (deleted is Ok) {
      for (final id in ids) {
        await context.cache.remove(MediaKind.movie, id);
      }
    }
    return deleted;
  }

  bool _ownMovies(List<ItemRef> refs) =>
      refs.isNotEmpty &&
      refs.every((ref) => _isMovie(ref, context.instance.id));

  @override
  ServiceResult<void> delete(
    ItemRef ref, {
    required bool deleteFiles,
    required bool addImportExclusion,
  }) async {
    if (!_isMovie(ref, context.instance.id)) return const Err(Validation([]));
    final deleted = await _forgettingGone(
      ref,
      api.deleteMovie(
        ref.remoteId,
        deleteFiles: deleteFiles,
        addImportExclusion: addImportExclusion,
      ),
    );
    if (deleted is Ok) {
      await context.cache.remove(MediaKind.movie, ref.remoteId);
    }
    return deleted;
  }

  @override
  ServiceResult<void> deleteFile(MediaFile file) =>
      api.deleteMovieFile(file.id);

  ServiceResult<void> _forgettingGone(
    ItemRef ref,
    ServiceResult<void> write,
  ) async {
    final result = await write;
    if (result case Err(error: NotFound())) {
      await context.cache.remove(MediaKind.movie, ref.remoteId);
    }
    return result;
  }
}

final class RadarrReleaseAdapter implements ReleaseProvider {
  RadarrReleaseAdapter(this._api, this._instanceId);

  final RadarrApi _api;
  final String _instanceId;

  @override
  ServiceResult<List<Release>> releases(MediaTarget target) async =>
      _isMovieTarget(target, _instanceId)
      ? await _api.shared.releases({'movieId': target.item.remoteId})
      : const Err(Validation([]));

  @override
  ServiceResult<void> grab(Release release) => _api.shared.grab(release);
}

final class RadarrCommandAdapter implements LibraryCommands {
  RadarrCommandAdapter(this._api, this._instanceId);

  final RadarrApi _api;
  final String _instanceId;

  @override
  bool supports(CommandAction action, MediaTarget target) =>
      _isMovieTarget(target, _instanceId);

  @override
  ServiceResult<Command> search(List<MediaTarget> targets) async =>
      targets.every((target) => _isMovieTarget(target, _instanceId))
      ? await _api.shared.startCommand('MoviesSearch', {
          'movieIds': [for (final target in targets) target.item.remoteId],
        })
      : const Err(Validation([]));

  @override
  ServiceResult<Command> refresh(MediaTarget target) async =>
      _isMovieTarget(target, _instanceId)
      ? await _api.shared.startCommand('RefreshMovie', {
          'movieIds': [target.item.remoteId],
        })
      : const Err(Validation([]));

  @override
  ServiceResult<Command> rescan(MediaTarget target) async =>
      _isMovieTarget(target, _instanceId)
      ? await _api.shared.startCommand('RescanMovie', {
          'movieId': target.item.remoteId,
        })
      : const Err(Validation([]));

  @override
  ServiceResult<Command> commandStatus(int commandId) =>
      _api.shared.commandStatus(commandId);

  @override
  Set<LibraryCommand> get libraryCommands => LibraryCommand.values.toSet();

  @override
  ServiceResult<Command> startLibraryCommand(LibraryCommand command) =>
      _api.shared.startWholeLibraryCommand(switch (command) {
        LibraryCommand.refreshAll => 'RefreshMovie',
        LibraryCommand.rssSync => 'RssSync',
        LibraryCommand.searchMissing => 'MissingMoviesSearch',
      });

  @override
  ServiceResult<Map<LibraryCommand, ServerTask>>
  runningLibraryCommands() async =>
      switch (await RadarrSystemAdapter(_api).tasks()) {
        Ok(:final value) => Ok({
          for (final task in value)
            if (task.isRunning) ?_named[task.name]: task,
        }),
        Err(:final error) => Err(error),
      };

  @override
  ServiceResult<int> missingCount() => _api.missingMovieCount();

  static const _named = {
    'RefreshMovie': LibraryCommand.refreshAll,
    'RssSync': LibraryCommand.rssSync,
    'MissingMoviesSearch': LibraryCommand.searchMissing,
  };
}

bool _isMovie(ItemRef ref, String instanceId) =>
    ref.kind == MediaKind.movie && ref.instanceId == instanceId;

bool _isMovieTarget(MediaTarget target, String instanceId) =>
    target.seasonNumber == null && _isMovie(target.item, instanceId);
