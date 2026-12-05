import '../../models/command.dart';
import '../../models/command_action.dart';
import '../../models/media_target.dart';
import '../capability.dart';
import '../service_result.dart';

abstract interface class CommandProvider implements Capability {
  bool supports(CommandAction action, MediaTarget target);

  ServiceResult<Command> search(List<MediaTarget> targets);

  ServiceResult<Command> refresh(MediaTarget target);

  ServiceResult<Command> rescan(MediaTarget target);

  ServiceResult<Command> commandStatus(int commandId);
}
