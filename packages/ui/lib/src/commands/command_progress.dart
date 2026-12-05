import 'package:core/core.dart';

final class CommandProgress {
  const CommandProgress({this.command, this.lost = false, this.failure});

  final Command? command;

  final bool lost;

  final ServiceFailure? failure;

  bool get busy => !lost && !(command?.isFinished ?? false);
}
