import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:ui/ui.dart';

import 'readarr_controllers.dart';
import 'readarr_sources.dart';

typedef TargetKey = (ReadarrSources, MediaTarget);

final class ReadarrActionsState {
  const ReadarrActionsState({
    this.monitored,
    this.savingMonitored = false,
    this.commands = const {},
    this.deletingFile = false,
  });

  final bool? monitored;

  final bool savingMonitored;

  final Map<CommandAction, CommandProgress> commands;

  final bool deletingFile;

  ReadarrActionsState _monitoring(bool? monitored, {bool saving = false}) =>
      ReadarrActionsState(
        monitored: monitored,
        savingMonitored: saving,
        commands: commands,
        deletingFile: deletingFile,
      );

  ReadarrActionsState _following(
    Map<CommandAction, CommandProgress> commands,
  ) => ReadarrActionsState(
    monitored: monitored,
    savingMonitored: savingMonitored,
    commands: commands,
    deletingFile: deletingFile,
  );

  ReadarrActionsState _deleting(bool deletingFile) => ReadarrActionsState(
    monitored: monitored,
    savingMonitored: savingMonitored,
    commands: commands,
    deletingFile: deletingFile,
  );
}

final readarrActionsProvider = NotifierProvider.autoDispose
    .family<ReadarrActionsController, ReadarrActionsState, TargetKey>(
      ReadarrActionsController.new,
    );

class ReadarrActionsController extends Notifier<ReadarrActionsState> {
  ReadarrActionsController(this.key);

  final TargetKey key;

  late CommandFollower _tasks;

  ItemRef? _author;

  ReadarrSources get _sources => key.$1;
  MediaTarget get _target => key.$2;
  ItemKey get _item => (_sources, _target.item);
  bool get _ofBook => _target.item.kind == MediaKind.book;

  @override
  ReadarrActionsState build() {
    _tasks = CommandFollower(
      commandStatus: _sources.commands.commandStatus,
      onChanged: (commands) => state = state._following(commands),
      onEnded: () => unawaited(reload()),
    );
    ref.onDispose(_tasks.dispose);
    if (_ofBook) {
      ref.listen(bookProvider(_item), fireImmediately: true, (_, book) {
        if (book case ViewData(:final value, :final staleness)) {
          _author = value.parent;
          if (staleness == null) _wasRead();
        }
      });
    } else {
      _author = _target.item;
      ref.listen(authorProvider(_item), (_, author) {
        if (author case ViewData(staleness: null)) _wasRead();
      });
    }
    return const ReadarrActionsState();
  }

  void _wasRead() {
    final now = stateOrNull;
    if (now != null && !now.savingMonitored && now.monitored != null) {
      state = now._monitoring(null);
    }
  }

  set shown(bool shown) => _tasks.shown = shown;

  // ignore: deprecated_member_use
  bool _isShown(ProviderBase<Object?> provider) => ref.exists(provider);

  Future<void> reload() async {
    if (!ref.mounted) return;
    ref.invalidate(historyProvider(_item));
    final reads = <Future<void>>[
      if (_ofBook) ...[
        ref.read(bookProvider(_item).notifier).reload(),
        ref.read(filesProvider(_item).notifier).reload(),
      ],
    ];
    if (_author case final author?) {
      final of = (_sources, author);
      if (!_ofBook || _isShown(authorProvider(of))) {
        reads.add(ref.read(authorProvider(of).notifier).reload());
      }
      if (!_ofBook || _isShown(booksProvider(of))) {
        reads.add(ref.read(booksProvider(of).notifier).reload());
      }
      ref.invalidate(historyProvider(of));
      if (!_ofBook) {
        for (final id in ref.read(openBooksProvider(_sources))) {
          final book = (_sources, id);
          if (ref.read(bookProvider(book)) case ViewData(:final value)
              when value.parent != author) {
            continue;
          }
          reads.add(ref.read(bookProvider(book).notifier).reload());
          if (_isShown(filesProvider(book))) {
            reads.add(ref.read(filesProvider(book).notifier).reload());
          }
          ref.invalidate(historyProvider(book));
        }
      }
    }
    await Future.wait(reads);
  }

  ServiceResult<void> setMonitored(bool monitored) async {
    final alive = ref.keepAlive();
    try {
      state = state._monitoring(monitored, saving: true);
      final result = await _sources.library.setMonitored(_target, monitored);
      if (!ref.mounted) return result;
      state = state._monitoring(result is Ok ? monitored : null);
      if (result is Ok) unawaited(reload());
      return result;
    } finally {
      alive.close();
    }
  }

  ServiceResult<Command> start(CommandAction action) => _tasks.start(
    action,
    () => switch (action) {
      CommandAction.search => _sources.commands.search([_target]),
      CommandAction.refresh => _sources.commands.refresh(_target),
      CommandAction.rescan => _sources.commands.rescan(_target),
    },
  );

  ServiceResult<void> deleteFile(MediaFile file) async {
    final alive = ref.keepAlive();
    try {
      state = state._deleting(true);
      final result = await _sources.library.deleteFile(file);
      if (!ref.mounted) return result;
      if (result case Ok() || Err(error: NotFound() || OutcomeUnknown())) {
        unawaited(
          reload().whenComplete(() {
            if (ref.mounted) state = state._deleting(false);
          }),
        );
      } else {
        state = state._deleting(false);
      }
      return result;
    } finally {
      alive.close();
    }
  }
}
