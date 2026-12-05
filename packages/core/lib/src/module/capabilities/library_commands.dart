import '../../models/command.dart';
import '../../models/library_command.dart';
import '../../models/server_task.dart';
import '../service_result.dart';
import 'command_provider.dart';

abstract interface class LibraryCommands implements CommandProvider {
  Set<LibraryCommand> get libraryCommands;

  ServiceResult<Command> startLibraryCommand(LibraryCommand command);

  ServiceResult<Map<LibraryCommand, ServerTask>> runningLibraryCommands();

  ServiceResult<int> missingEpisodeCount();
}
