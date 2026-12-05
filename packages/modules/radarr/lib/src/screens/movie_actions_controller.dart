import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import 'movie_detail_controller.dart';

final class MovieActionsState {
  const MovieActionsState({
    this.monitored,
    this.savingMonitored = false,
    this.commands = const {},
    this.deletingFile = false,
  });

  final bool? monitored;

  final bool savingMonitored;

  final Map<CommandAction, CommandProgress> commands;

  final bool deletingFile;

  MovieActionsState _monitoring(bool? monitored, {bool saving = false}) =>
      MovieActionsState(
        monitored: monitored,
        savingMonitored: saving,
        commands: commands,
        deletingFile: deletingFile,
      );

  MovieActionsState _following(Map<CommandAction, CommandProgress> commands) =>
      MovieActionsState(
        monitored: monitored,
        savingMonitored: savingMonitored,
        commands: commands,
        deletingFile: deletingFile,
      );

  MovieActionsState _deleting(bool deletingFile) => MovieActionsState(
    monitored: monitored,
    savingMonitored: savingMonitored,
    commands: commands,
    deletingFile: deletingFile,
  );
}

final movieActionsProvider = NotifierProvider.autoDispose
    .family<MovieActionsController, MovieActionsState, MovieDetailSource>(
      MovieActionsController.new,
    );

class MovieActionsController extends Notifier<MovieActionsState> {
  MovieActionsController(this.source);

  final MovieDetailSource source;

  late CommandFollower _tasks;

  @override
  MovieActionsState build() {
    _tasks = CommandFollower(
      commandStatus: source.commands.commandStatus,
      onChanged: (commands) => state = state._following(commands),
      onEnded: () => unawaited(reload()),
    );
    ref.onDispose(_tasks.dispose);
    ref.listen(movieDetailProvider(source).select((state) => state.movie), (
      _,
      movie,
    ) {
      if (movie case ViewData(staleness: null)
          when !state.savingMonitored && state.monitored != null) {
        state = state._monitoring(null);
      }
    });
    return const MovieActionsState();
  }

  set shown(bool shown) => _tasks.shown = shown;

  Future<void> reload() async {
    if (!ref.mounted) return;
    await ref.read(movieDetailProvider(source).notifier).refresh();
  }

  ServiceResult<void> setMonitored(bool monitored) async {
    state = state._monitoring(monitored, saving: true);
    final result = await source.library.setMonitored(
      MediaTarget(source.item),
      monitored,
    );
    if (!ref.mounted) return result;
    state = state._monitoring(result is Ok ? monitored : null);
    if (result is Ok) unawaited(reload());
    return result;
  }

  ServiceResult<Command> start(CommandAction action) {
    final target = MediaTarget(source.item);
    return _tasks.start(
      action,
      () => switch (action) {
        CommandAction.search => source.commands.search([target]),
        CommandAction.refresh => source.commands.refresh(target),
        CommandAction.rescan => source.commands.rescan(target),
      },
    );
  }

  ServiceResult<void> deleteFile(MediaFile file) async {
    state = state._deleting(true);
    final result = await source.library.deleteFile(file);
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
  }
}
