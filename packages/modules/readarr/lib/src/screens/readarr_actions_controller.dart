import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:ui/ui.dart';

import 'readarr_controllers.dart';
import 'readarr_sources.dart';

/// An author or book of one instance.
typedef TargetKey = (ReadarrSources, MediaTarget);

/// The changes under way on one screen.
final class ReadarrActionsState {
  /// Creates a [ReadarrActionsState].
  const ReadarrActionsState({
    this.monitored,
    this.savingMonitored = false,
    this.commands = const {},
    this.deletingFile = false,
  });

  /// What monitoring was set to, until the server has been read again. Null
  /// where what was read says.
  final bool? monitored;

  /// Whether a change of monitoring awaits the server's answer.
  final bool savingMonitored;

  /// The tasks started from this screen.
  final Map<CommandAction, CommandProgress> commands;

  /// Whether a file is being deleted, or the files read again after it.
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

/// The changes of one screen, for as long as it is shown.
final readarrActionsProvider = NotifierProvider.autoDispose
    .family<ReadarrActionsController, ReadarrActionsState, TargetKey>(
      ReadarrActionsController.new,
    );

/// Sends the user's changes, each once, and follows the tasks they start.
///
/// After a change, what this screen shows is read again, and so is what the
/// screens beneath it show of the same author: the author, the list of books,
/// and single books and their files.
class ReadarrActionsController extends Notifier<ReadarrActionsState> {
  /// Creates the controller of the target of [key].
  ReadarrActionsController(this.key);

  /// Whose, and what.
  final TargetKey key;

  late CommandFollower _tasks;

  // The author of the target; for a book, once the book has said.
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
    // What is read from the server replaces what was set here.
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
    // There is no state yet while build runs, and nothing to replace.
    final now = stateOrNull;
    if (now != null && !now.savingMonitored && now.monitored != null) {
      state = now._monitoring(null);
    }
  }

  /// Whether the screen is shown; tasks are not read while it is covered.
  set shown(bool shown) => _tasks.shown = shown;

  // The replacement the deprecation names, `provider.exist`, is not in
  // Riverpod 3.5.0.
  // ignore: deprecated_member_use
  bool _isShown(ProviderBase<Object?> provider) => ref.exists(provider);

  /// Reads from the server again.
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
      // From a book's screen, only what a screen beneath it already shows.
      if (!_ofBook || _isShown(authorProvider(of))) {
        reads.add(ref.read(authorProvider(of).notifier).reload());
      }
      if (!_ofBook || _isShown(booksProvider(of))) {
        reads.add(ref.read(booksProvider(of).notifier).reload());
      }
      ref.invalidate(historyProvider(of));
      // A change to an author reaches the books that are open.
      if (!_ofBook) {
        for (final id in ref.read(openBooksProvider(_sources))) {
          final book = (_sources, id);
          // One that has not said its author yet may be of this one.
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

  /// Turns monitoring on or off. The new value shows at once and is taken back
  /// if the server does not accept it.
  ServiceResult<void> setMonitored(bool monitored) async {
    // Kept until the server has answered, also if the screen is left, so that
    // the screens beneath it are read again.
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

  /// Starts the task [action] and follows it.
  ServiceResult<Command> start(CommandAction action) => _tasks.start(
    action,
    () => switch (action) {
      CommandAction.search => _sources.commands.search([_target]),
      CommandAction.refresh => _sources.commands.refresh(_target),
      CommandAction.rescan => _sources.commands.rescan(_target),
    },
  );

  /// Deletes [file], which this instance listed. The book is read again where
  /// the file is, or may be, gone.
  ServiceResult<void> deleteFile(MediaFile file) async {
    final alive = ref.keepAlive();
    try {
      state = state._deleting(true);
      final result = await _sources.library.deleteFile(file);
      if (!ref.mounted) return result;
      if (result case Ok() || Err(error: NotFound() || OutcomeUnknown())) {
        // Files stay out of reach until they have been read again.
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
