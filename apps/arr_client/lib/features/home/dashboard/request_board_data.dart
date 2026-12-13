library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../calendar/service_answer.dart';
import '../../calendar/service_read_notifier.dart';

final requestBoardProvider = NotifierProvider.autoDispose
    .family<_BoardRead, ServiceAnswers<RequestBoard>?, String>(_BoardRead.new);

class _BoardRead extends ServiceReadNotifier<RequestProvider, RequestBoard> {
  _BoardRead(this.instanceId);

  final String instanceId;

  @override
  CapabilityKind<RequestProvider> get kind => CapabilityKind.request;

  @override
  bool asks(ActiveInstance active) => active.instance.id == instanceId;

  @override
  bool offers(RequestProvider provider) => provider is RequestOverview;

  @override
  ServiceResult<List<RequestBoard>> read(RequestProvider provider) async =>
      switch (await (provider as RequestOverview).board()) {
        Ok(:final value) => Ok([value]),
        Err(:final error) => Err(error),
      };
}
