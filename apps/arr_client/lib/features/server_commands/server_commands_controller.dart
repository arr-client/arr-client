library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;

import '../../app/providers.dart';
import '../library/manage/manage_calls.dart';
import 'server_commands_state.dart';

const serverCommandsPollEvery = Duration(seconds: 3);

const _readAttempts = 3;

sealed class ServerCommandStart {
  const ServerCommandStart();
}

final class CommandStarted extends ServerCommandStart {
  const CommandStarted(this.command);

  final Command command;
}

final class CommandAlreadyRunning extends ServerCommandStart {
  const CommandAlreadyRunning();
}

final class CommandNotStarted extends ServerCommandStart {
  const CommandNotStarted(this.failure);

  final ServiceFailure failure;
}

final serverCommandsProvider = NotifierProvider.autoDispose
    .family<ServerCommandsController, ServerCommandsState, String>(
      ServerCommandsController.new,
    );

class ServerCommandsController extends Notifier<ServerCommandsState> {
  ServerCommandsController(this.instanceId);

  final String instanceId;

  Timer? _timer;
  KeepAliveLink? _alive;
  final _asking = <LibraryCommand>{};
  var _reading = false;
  var _failedReads = 0;

  @override
  ServerCommandsState build() {
    ref.onDispose(() => _timer?.cancel());
    unawaited(Future.microtask(check));
    return const ServerCommandsState();
  }

  ActiveInstance? get _active => ref.read(scopeProvider)?.instance(instanceId);

  LibraryCommands? get _commands {
    final active = _active;
    if (active == null || !active.isCurrent) return null;
    final provider = active.capability(CapabilityKind.command);
    return provider is LibraryCommands ? provider : null;
  }

  Future<void> check() async {
    if (!ref.mounted || _reading) return;
    final commands = _commands;
    if (commands == null) return;
    _reading = true;
    try {
      final services = ref.read(appServicesProvider);
      final result = await readOf(services, commands.runningLibraryCommands);
      if (!ref.mounted) return;
      switch (result) {
        case Ok(:final value):
          _failedReads = 0;
          state = state.copyWith(
            onServer: value,
            read: true,
            readFailure: () => null,
          );
          await _settle(commands, value);
        case Err(:final error):
          _failedReads++;
          state = state.copyWith(read: true, readFailure: () => error);
          if (_failedReads >= _readAttempts) _giveUp();
      }
    } finally {
      _reading = false;
    }
    if (ref.mounted) _after();
  }

  Future<void> _settle(
    LibraryCommands commands,
    Map<LibraryCommand, ServerTask> onServer,
  ) async {
    final services = ref.read(appServicesProvider);
    for (final MapEntry(key: command, value: run) in state.runs.entries) {
      final started = run.command;
      if (started == null || started.isFinished || run.lost) continue;
      if (onServer[command]?.id == started.id) continue;
      final result = await readOf(
        services,
        () => commands.commandStatus(started.id),
      );
      if (!ref.mounted) return;
      final now = state.runs[command];
      if (now == null || now.command?.id != started.id) continue;
      _put(command, switch (result) {
        Ok(:final value) => now.copyWith(command: value, failedReads: 0),
        Err(:final error) =>
          error is NotFound || now.failedReads + 1 >= _readAttempts
              ? now.copyWith(
                  lost: true,
                  failure: () => error,
                  failedReads: now.failedReads + 1,
                )
              : now.copyWith(failedReads: now.failedReads + 1),
      });
    }
  }

  void _giveUp() {
    state = state.copyWith(
      runs: {
        for (final MapEntry(:key, :value) in state.runs.entries)
          key: value.command != null && !value.command!.isFinished
              ? value.copyWith(lost: true)
              : value,
      },
    );
  }

  void _put(LibraryCommand command, ServerCommandRun run) {
    state = state.copyWith(runs: {...state.runs, command: run});
  }

  void _after() {
    if (state.anyBusy) {
      _alive ??= ref.keepAlive();
      _timer ??= Timer(serverCommandsPollEvery, () {
        _timer = null;
        unawaited(_poll());
      });
    } else {
      _alive?.close();
      _alive = null;
    }
  }

  Future<void> _poll() async {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
      if (ref.mounted) _after();
      return;
    }
    await check();
  }

  ServerCommandStart? _blocked(LibraryCommand command) =>
      state.phase(command).busy ? const CommandAlreadyRunning() : null;

  Future<ServerCommandStart> start(LibraryCommand command) async {
    if (_blocked(command) case final blocked?) return blocked;
    final commands = _commands;
    if (commands == null) return const CommandNotStarted(Unreachable());
    _put(command, const ServerCommandRun(sending: true));
    _alive ??= ref.keepAlive();
    final services = ref.read(appServicesProvider);

    final running = await readOf(services, commands.runningLibraryCommands);
    if (!ref.mounted) return const CommandNotStarted(Unreachable());
    if (running case Ok(:final value) when value.containsKey(command)) {
      state = state.copyWith(
        onServer: value,
        read: true,
        readFailure: () => null,
        runs: {...state.runs}..remove(command),
      );
      _after();
      return const CommandAlreadyRunning();
    }

    if (running case Err(:final error)) {
      state = state.copyWith(
        runs: {
          ...state.runs,
          command: ServerCommandRun(failure: error),
        },
        read: true,
        readFailure: () => error,
      );
      _after();
      return CommandNotStarted(error);
    }

    final active = _active;
    final result = active == null
        ? const Err<Command, ServiceFailure>(Unreachable())
        : await sendOnce(
            services,
            active,
            () => commands.startLibraryCommand(command),
          );
    if (!ref.mounted) return const CommandNotStarted(OutcomeUnknown());
    switch (result) {
      case Ok(:final value):
        _put(command, ServerCommandRun(command: value));
        _after();
        unawaited(check());
        return CommandStarted(value);
      case Err(:final error):
        _put(command, ServerCommandRun(failure: error));
        if (error is OutcomeUnknown) unawaited(check());
        _after();
        return CommandNotStarted(error);
    }
  }

  bool beginAsking(LibraryCommand command) =>
      !state.phase(command).busy && _asking.add(command);

  void endAsking(LibraryCommand command) => _asking.remove(command);

  Future<int?> missingEpisodes() async {
    final commands = _commands;
    if (commands == null) return null;
    final result = await readOf(
      ref.read(appServicesProvider),
      commands.missingEpisodeCount,
    );
    return switch (result) {
      Ok(:final value) => value,
      Err() => null,
    };
  }
}
