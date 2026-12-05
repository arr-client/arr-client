import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import 'command_progress.dart';

final class CommandFollower {
  CommandFollower({
    required this.commandStatus,
    required this.onChanged,
    required this.onEnded,
  });

  final ServiceResult<Command> Function(int commandId) commandStatus;

  final void Function(Map<CommandAction, CommandProgress> commands) onChanged;

  final VoidCallback onEnded;

  static const pollEvery = Duration(seconds: 3);

  static const _attempts = 3;

  bool shown = true;

  final _timers = <CommandAction, Timer>{};
  var _commands = const <CommandAction, CommandProgress>{};
  var _disposed = false;

  ServiceResult<Command> start(
    CommandAction action,
    ServiceResult<Command> Function() send,
  ) async {
    _timers.remove(action)?.cancel();
    _set(action, const CommandProgress());
    final result = await send();
    if (_disposed) return result;
    switch (result) {
      case Ok(:final value):
        _follow(action, value);
      case Err():
        _set(action, null);
    }
    return result;
  }

  void dispose() {
    _disposed = true;
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
  }

  void _set(CommandAction action, CommandProgress? progress) {
    _commands = Map.unmodifiable({
      for (final MapEntry(:key, :value) in _commands.entries)
        if (key != action) key: value,
      action: ?progress,
    });
    onChanged(_commands);
  }

  void _follow(CommandAction action, Command command) {
    _set(action, CommandProgress(command: command));
    if (command.isFinished) {
      onEnded();
    } else {
      _schedule(action, command, 0);
    }
  }

  void _schedule(CommandAction action, Command command, int failures) {
    _timers[action] = Timer(
      pollEvery,
      () => unawaited(_poll(action, command, failures)),
    );
  }

  Future<void> _poll(
    CommandAction action,
    Command command,
    int failures,
  ) async {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (!shown || lifecycle != null && lifecycle != AppLifecycleState.resumed) {
      _schedule(action, command, failures);
      return;
    }
    final result = await commandStatus(command.id);
    if (_disposed) return;
    switch (result) {
      case Ok(:final value):
        _follow(action, value);
      case Err(:final error)
          when error is! NotFound && failures + 1 < _attempts:
        _schedule(action, command, failures + 1);
      case Err(:final error):
        _set(
          action,
          CommandProgress(command: command, lost: true, failure: error),
        );
        onEnded();
    }
  }
}
