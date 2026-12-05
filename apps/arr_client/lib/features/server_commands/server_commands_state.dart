library;

import 'package:core/core.dart';

enum ServerCommandPhase {
  idle,
  sending,
  queued,
  running,
  succeeded,
  failed,
  unknown,
}

extension ServerCommandPhaseLook on ServerCommandPhase {
  bool get busy => switch (this) {
    ServerCommandPhase.sending ||
    ServerCommandPhase.queued ||
    ServerCommandPhase.running => true,
    _ => false,
  };
}

final class ServerCommandRun {
  const ServerCommandRun({
    this.command,
    this.sending = false,
    this.failure,
    this.lost = false,
    this.failedReads = 0,
  });

  final Command? command;

  final bool sending;

  final ServiceFailure? failure;

  final bool lost;

  final int failedReads;

  ServerCommandRun copyWith({
    Command? command,
    bool? sending,
    ServiceFailure? Function()? failure,
    bool? lost,
    int? failedReads,
  }) => ServerCommandRun(
    command: command ?? this.command,
    sending: sending ?? this.sending,
    failure: failure == null ? this.failure : failure(),
    lost: lost ?? this.lost,
    failedReads: failedReads ?? this.failedReads,
  );
}

final class ServerCommandsState {
  const ServerCommandsState({
    this.runs = const {},
    this.onServer = const {},
    this.read = false,
    this.readFailure,
  });

  final Map<LibraryCommand, ServerCommandRun> runs;

  final Map<LibraryCommand, ServerTask> onServer;

  final bool read;

  final ServiceFailure? readFailure;

  ServerCommandsState copyWith({
    Map<LibraryCommand, ServerCommandRun>? runs,
    Map<LibraryCommand, ServerTask>? onServer,
    bool? read,
    ServiceFailure? Function()? readFailure,
  }) => ServerCommandsState(
    runs: runs ?? this.runs,
    onServer: onServer ?? this.onServer,
    read: read ?? this.read,
    readFailure: readFailure == null ? this.readFailure : readFailure(),
  );

  ServerCommandPhase phase(LibraryCommand command) {
    final run = runs[command];
    if (run != null && run.sending) return ServerCommandPhase.sending;
    final started = run?.command;
    if (started != null && !started.isFinished && !(run?.lost ?? false)) {
      final task = onServer[command];
      final status = task != null && task.id == started.id
          ? task.status
          : started.status;
      return status == CommandStatus.queued
          ? ServerCommandPhase.queued
          : ServerCommandPhase.running;
    }
    if (onServer[command] case final task?) {
      return task.status == CommandStatus.queued
          ? ServerCommandPhase.queued
          : ServerCommandPhase.running;
    }
    if (run == null) return ServerCommandPhase.idle;
    if (run.lost) return ServerCommandPhase.unknown;
    if (started != null) {
      return switch (started.outcome) {
        CommandOutcome.succeeded => ServerCommandPhase.succeeded,
        CommandOutcome.failed => ServerCommandPhase.failed,
        _ => ServerCommandPhase.unknown,
      };
    }
    return switch (run.failure) {
      null => ServerCommandPhase.idle,
      OutcomeUnknown() => ServerCommandPhase.unknown,
      _ => ServerCommandPhase.failed,
    };
  }

  bool get anyBusy => LibraryCommand.values.any((c) => phase(c).busy);
}
