library;

import 'package:core/core.dart';
import 'package:ui/ui.dart';

import '../api/readarr_api.dart';
import '../l10n/generated/readarr_localizations.dart';
import '../models/json_fields.dart';
import 'monitor_options.dart';

final class ReadarrLibraryWrites {
  ReadarrLibraryWrites(this._api, this._cache);

  final ReadarrApi _api;
  final CacheScope _cache;

  ServiceResult<void> setMonitored(MediaTarget target, bool monitored) {
    final ref = target.item;
    if (ref.instanceId == _api.instanceId && target.seasonNumber == null) {
      switch (ref.kind) {
        case MediaKind.author:
          return _forgettingGone(
            ref,
            _api.shared.edit(
              'author/${ref.remoteId}',
              ItemEdit(monitored: monitored),
            ),
          );
        case MediaKind.book:
          return _forgettingGone(
            ref,
            _api.monitorBooks([ref.remoteId], monitored: monitored),
          );
        default:
      }
    }
    throw _unsupported(ref);
  }

  ServiceResult<void> applyMonitorOption(ItemRef ref, String optionId) {
    final id = _authorId(ref);
    if (!readarrMonitorOptions.any((option) => option.id == optionId)) {
      throw ArgumentError.value(optionId, 'optionId', 'not an option');
    }
    return _forgettingGone(ref, _api.bookshelf([id], monitor: optionId));
  }

  ServiceResult<void> bulkMonitoring(List<ItemRef> refs, String optionId) {
    final ids = _authorIds(refs);
    if (!readarrMonitorOptions.any((option) => option.id == optionId)) {
      throw ArgumentError.value(optionId, 'optionId', 'not an option');
    }
    return _api.bookshelf(ids, monitor: optionId);
  }

  ServiceResult<void> checkRename() async {
    final ServiceFailure cause;
    switch (await _api.naming()) {
      case Ok(:final value):
        switch (value['renameBooks']) {
          case true:
            return const Ok(null);
          case false:
            return Err(
              NotReady(
                (context) => ReadarrLocalizations.of(context).renamingOff,
              ),
            );
          default:
            cause = const MalformedResponse();
        }
      case Err(:final error):
        cause = error;
    }
    return Err(
      NotReady(
        (context) => [
          ReadarrLocalizations.of(context).namingUnread,
          failureMessage(context, cause),
        ].join('\n'),
      ),
    );
  }

  ServiceResult<void> bulkRename(List<ItemRef> refs) async {
    final ids = _authorIds(refs);
    if (await checkRename() case Err(:final error)) return Err(error);
    final started = await _api.shared.startCommand('RenameAuthor', {
      'authorIds': ids,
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
    final ids = _authorIds(refs);
    var deleted = 0;
    for (final id in ids) {
      final result = await _api.delete(
        'author/$id',
        deleteFiles: deleteFiles,
        addImportListExclusion: addImportExclusion,
      );
      if (result case Err(:final error) when error is! NotFound) {
        return Err(deleted == 0 ? error : const OutcomeUnknown());
      }
      deleted++;
      await _cache.remove(MediaKind.author, id);
    }
    return const Ok(null);
  }

  ServiceResult<void> edit(ItemRef ref, ItemEdit changes) {
    if (_isAuthor(ref)) {
      return _forgettingGone(
        ref,
        _api.shared.edit(
          _path(ref),
          ItemEdit(
            monitored: changes.monitored,
            qualityProfileId: changes.qualityProfileId,
            metadataProfileId: changes.metadataProfileId,
            monitorNewItems: changes.monitorNewItems,
            tagIds: changes.tagIds,
          ),
        ),
      );
    }
    final monitored = changes.monitored;
    if (monitored == null) return Future.value(const Ok(null));
    return _forgettingGone(ref, _editBook(ref.remoteId, monitored));
  }

  ServiceResult<void> bulkEdit(List<ItemRef> refs, BulkEdit changes) =>
      _api.shared.bulkEdit(
        'author/editor',
        idsField: 'authorIds',
        ids: refs.map(_authorId).toList(),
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
      _api.deleteBookFile(file.id);

  ServiceResult<void> _editBook(int id, bool monitored) async {
    switch (await _api.editions(id)) {
      case Err(error: NotFound()):
        return const Err(ServerError(statusCode: 404));
      case Err(:final error):
        return Err(error);
      case Ok(value: final editions):
        return _api.shared.update('book/$id', (record) {
          record['editions'] = editions;
          record['monitored'] = monitored;
        });
    }
  }

  bool _isAuthor(ItemRef ref) {
    if (ref.instanceId == _api.instanceId) {
      if (ref.kind == MediaKind.author) return true;
      if (ref.kind == MediaKind.book) return false;
    }
    throw _unsupported(ref);
  }

  String _path(ItemRef ref) =>
      '${_isAuthor(ref) ? 'author' : 'book'}/${ref.remoteId}';

  int _authorId(ItemRef ref) =>
      ref.instanceId == _api.instanceId && ref.kind == MediaKind.author
      ? ref.remoteId
      : throw _unsupported(ref);

  List<int> _authorIds(List<ItemRef> refs) {
    if (refs.isEmpty) throw ArgumentError.value(refs, 'refs', 'is empty');
    return [for (final ref in refs) _authorId(ref)];
  }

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

final class ReadarrCommandAdapter implements LibraryCommands {
  ReadarrCommandAdapter(this._api);

  final ReadarrApi _api;

  @override
  bool supports(CommandAction action, MediaTarget target) {
    if (target.item.instanceId != _api.instanceId ||
        target.seasonNumber != null) {
      return false;
    }
    return switch (target.item.kind) {
      MediaKind.author => true,
      MediaKind.book => action != CommandAction.rescan,
      _ => false,
    };
  }

  @override
  ServiceResult<Command> search(List<MediaTarget> targets) {
    if (!targets.every((target) => supports(CommandAction.search, target))) {
      throw ArgumentError.value(targets, 'targets', 'cannot be searched');
    }
    if (targets.every((target) => target.item.kind == MediaKind.book)) {
      return _api.shared.startCommand('BookSearch', {
        'bookIds': [for (final target in targets) target.item.remoteId],
      });
    }
    if (targets case [final target]) {
      return _api.shared.startCommand('AuthorSearch', {
        'authorId': target.item.remoteId,
      });
    }
    throw ArgumentError.value(targets, 'targets', 'not one search');
  }

  @override
  ServiceResult<Command> refresh(MediaTarget target) {
    _require(CommandAction.refresh, target);
    final id = target.item.remoteId;
    return target.item.kind == MediaKind.author
        ? _api.shared.startCommand('RefreshAuthor', {'authorId': id})
        : _api.shared.startCommand('RefreshBook', {'bookId': id});
  }

  @override
  ServiceResult<Command> rescan(MediaTarget target) {
    _require(CommandAction.rescan, target);
    return _rescan(target.item.remoteId);
  }

  @override
  ServiceResult<Command> commandStatus(int commandId) =>
      _api.shared.commandStatus(commandId);

  @override
  Set<LibraryCommand> get libraryCommands => LibraryCommand.values.toSet();

  @override
  ServiceResult<Command> startLibraryCommand(LibraryCommand command) =>
      _api.shared.startWholeLibraryCommand(switch (command) {
        LibraryCommand.refreshAll => 'RefreshAuthor',
        LibraryCommand.rssSync => 'RssSync',
        LibraryCommand.searchMissing => 'MissingBookSearch',
      });

  @override
  ServiceResult<Map<LibraryCommand, ServerTask>>
  runningLibraryCommands() async => switch (await _api.commandTasks()) {
    Ok(:final value) => Ok({
      for (final task in value)
        if (task.isRunning) ?_named[task.name]: task,
    }),
    Err(:final error) => Err(error),
  };

  @override
  ServiceResult<int> missingCount() => _api.missingBookCount();

  static const _named = {
    'RefreshAuthor': LibraryCommand.refreshAll,
    'RssSync': LibraryCommand.rssSync,
    'MissingBookSearch': LibraryCommand.searchMissing,
  };

  ServiceResult<Command> _rescan(int authorId) async {
    final String folder;
    switch (await _api.author(authorId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final path = optionalText(value, 'path');
        if (path == null) return const Err(MalformedResponse());
        folder = path;
    }
    return _api.shared.startCommand('RescanFolders', {
      'folders': [folder],
      'authorIds': [authorId],
      'addNewAuthors': false,
    });
  }

  void _require(CommandAction action, MediaTarget target) {
    if (!supports(action, target)) throw _unsupported(target.item);
  }
}

final class ReadarrReleaseAdapter implements ReleaseProvider {
  ReadarrReleaseAdapter(this._api);

  final ReadarrApi _api;

  @override
  ServiceResult<List<Release>> releases(MediaTarget target) {
    final ref = target.item;
    if (ref.instanceId == _api.instanceId && target.seasonNumber == null) {
      switch (ref.kind) {
        case MediaKind.book:
          return _api.shared.releases({'bookId': ref.remoteId});
        case MediaKind.author:
          return _api.shared.releases({'authorId': ref.remoteId});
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
