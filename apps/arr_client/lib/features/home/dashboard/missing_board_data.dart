library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../calendar/service_answer.dart';
import '../../calendar/service_read_notifier.dart';

final missingBoardProvider = NotifierProvider.autoDispose
    .family<_MissingRead, ServiceAnswers<int>?, String>(_MissingRead.new);

class _MissingRead extends ServiceReadNotifier<CommandProvider, int> {
  _MissingRead(this.instanceId);

  final String instanceId;

  @override
  CapabilityKind<CommandProvider> get kind => CapabilityKind.command;

  @override
  bool asks(ActiveInstance active) => active.instance.id == instanceId;

  @override
  bool offers(CommandProvider provider) => provider is LibraryCommands;

  @override
  ServiceResult<List<int>> read(CommandProvider provider) async =>
      switch (await (provider as LibraryCommands).missingCount()) {
        Ok(:final value) => Ok([value]),
        Err(:final error) => Err(error),
      };
}
