library;

import 'dart:async';

import 'package:core/core.dart';

import '../server_commands/support.dart';

class SearchCommands extends FakeLibraryCommands {
  final searched = <List<MediaTarget>>[];

  Result<Command, ServiceFailure>? answer;

  Completer<void>? held;

  @override
  bool supports(CommandAction action, MediaTarget target) =>
      action == CommandAction.search;

  @override
  ServiceResult<Command> search(List<MediaTarget> targets) async {
    searched.add(targets);
    await held?.future;
    return answer ??
        const Ok(Command(id: 1, name: 'x', status: CommandStatus.queued));
  }
}
