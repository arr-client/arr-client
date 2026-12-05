import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:ui/ui.dart';

import 'sonarr_controllers.dart';
import 'sonarr_sources.dart';

typedef TargetKey = (SonarrSources, MediaTarget);

final class SonarrActionsState {
  const SonarrActionsState({
    this.monitored,
    this.savingMonitored = false,
    this.commands = const {},
    this.deletingFile = false,
  });

  final bool? monitored;

  final bool savingMonitored;

  final Map<CommandAction, CommandProgress> commands;

  final bool deletingFile;

  SonarrActionsState _monitoring(bool? monitored, {bool saving = false}) =>
      SonarrActionsState(
        monitored: monitored,
        savingMonitored: saving,
        commands: commands,
        deletingFile: deletingFile,
      );

  SonarrActionsState _following(Map<CommandAction, CommandProgress> commands) =>
      SonarrActionsState(
        monitored: monitored,
        savingMonitored: savingMonitored,
        commands: commands,
        deletingFile: deletingFile,
      );

  SonarrActionsState _deleting(bool deletingFile) => SonarrActionsState(
    monitored: monitored,
    savingMonitored: savingMonitored,
    commands: commands,
    deletingFile: deletingFile,
  );
}

final sonarrActionsProvider = NotifierProvider.autoDispose
    .family<SonarrActionsController, SonarrActionsState, TargetKey>(
      SonarrActionsController.new,
    );

class SonarrActionsController extends Notifier<SonarrActionsState> {
  SonarrActionsController(this.key);

  final TargetKey key;

  late CommandFollower _tasks;

  ItemRef? _series;

  SonarrSources get _sources => key.$1;
  MediaTarget get _target => key.$2;
  ItemKey get _item => (_sources, _target.item);
  bool get _ofEpisode => _target.item.kind == MediaKind.episode;

  @override
  SonarrActionsState build() {
    _tasks = CommandFollower(
      commandStatus: _sources.commands.commandStatus,
      onChanged: (commands) => state = state._following(commands),
      onEnded: () => unawaited(reload()),
    );
    ref.onDispose(_tasks.dispose);
    if (_ofEpisode) {
      ref.listen(episodeProvider(_item), fireImmediately: true, (_, episode) {
        if (episode case ViewData(:final value, :final staleness)) {
          _series = value.parent;
          if (staleness == null) _wasRead();
        }
      });
    } else {
      _series = _target.item;
      ref.listen(seriesProvider(_item), (_, series) {
        if (series case ViewData(staleness: null)) _wasRead();
      });
    }
    return const SonarrActionsState();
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
      if (_ofEpisode) ref.read(episodeProvider(_item).notifier).reload(),
    ];
    if (_series case final series?) {
      final of = (_sources, series);
      if (!_ofEpisode || _isShown(seriesProvider(of))) {
        reads.add(ref.read(seriesProvider(of).notifier).reload());
      }
      if (!_ofEpisode || _isShown(episodesProvider(of))) {
        reads.add(ref.read(episodesProvider(of).notifier).reload());
      }
      ref.invalidate(historyProvider(of));
      for (final id in ref.read(openEpisodesProvider(_sources))) {
        if (id == _target.item) continue;
        final episode = (_sources, id);
        if (ref.read(episodeProvider(episode)) case ViewData(:final value)
            when value.parent != series) {
          continue;
        }
        reads.add(ref.read(episodeProvider(episode).notifier).reload());
        ref.invalidate(historyProvider(episode));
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
