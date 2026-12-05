import 'command_outcome.dart';
import 'command_result.dart';
import 'command_status.dart';

final class Command {
  const Command({
    required this.id,
    required this.name,
    required this.status,
    this.result,
    this.message,
  });

  final int id;

  final String name;

  final CommandStatus status;

  final CommandResult? result;

  final String? message;

  CommandOutcome get outcome => switch (status) {
    CommandStatus.queued || CommandStatus.started => CommandOutcome.pending,
    CommandStatus.completed => switch (result) {
      null || CommandResult.successful => CommandOutcome.succeeded,
      CommandResult.unsuccessful => CommandOutcome.failed,
      CommandResult.indeterminate ||
      CommandResult.unknown => CommandOutcome.unknown,
    },
    CommandStatus.failed ||
    CommandStatus.aborted ||
    CommandStatus.cancelled ||
    CommandStatus.orphaned => CommandOutcome.failed,
    CommandStatus.unknown => CommandOutcome.unknown,
  };

  bool get isFinished => outcome != CommandOutcome.pending;
}
