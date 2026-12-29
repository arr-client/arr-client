library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../calendar/service_answer.dart';
import '../../calendar/service_read_notifier.dart';

final subtitleBoardProvider = NotifierProvider.autoDispose
    .family<_SummaryRead, ServiceAnswers<SubtitleSummary>?, String>(
      _SummaryRead.new,
    );

final subtitleProvidersProvider = NotifierProvider.autoDispose
    .family<_ProvidersRead, ServiceAnswers<SubtitleProviderCounts>?, String>(
      _ProvidersRead.new,
    );

final subtitleWaitingProvider = NotifierProvider.autoDispose
    .family<_WaitingRead, ServiceAnswers<SubtitleWaitingRead>?, String>(
      _WaitingRead.new,
    );

class _WaitingRead
    extends ServiceReadNotifier<SubtitleProvider, SubtitleWaitingRead> {
  _WaitingRead(this.instanceId);

  final String instanceId;

  @override
  CapabilityKind<SubtitleProvider> get kind => CapabilityKind.subtitle;

  @override
  bool asks(ActiveInstance active) => active.instance.id == instanceId;

  @override
  bool offers(SubtitleProvider provider) => provider is SubtitleOverview;

  @override
  ServiceResult<List<SubtitleWaitingRead>> read(
    SubtitleProvider provider,
  ) async => switch (await (provider as SubtitleOverview).waiting()) {
    Ok(:final value) => Ok([value]),
    Err(:final error) => Err(error),
  };
}

class _ProvidersRead
    extends ServiceReadNotifier<SubtitleProvider, SubtitleProviderCounts> {
  _ProvidersRead(this.instanceId);

  final String instanceId;

  @override
  CapabilityKind<SubtitleProvider> get kind => CapabilityKind.subtitle;

  @override
  bool asks(ActiveInstance active) => active.instance.id == instanceId;

  @override
  bool offers(SubtitleProvider provider) => provider is SubtitleOverview;

  @override
  ServiceResult<List<SubtitleProviderCounts>> read(
    SubtitleProvider provider,
  ) async => switch (await (provider as SubtitleOverview).providerCounts()) {
    Ok(:final value) => Ok([value]),
    Err(:final error) => Err(error),
  };
}

class _SummaryRead
    extends ServiceReadNotifier<SubtitleProvider, SubtitleSummary> {
  _SummaryRead(this.instanceId);

  final String instanceId;

  @override
  CapabilityKind<SubtitleProvider> get kind => CapabilityKind.subtitle;

  @override
  bool asks(ActiveInstance active) => active.instance.id == instanceId;

  @override
  bool offers(SubtitleProvider provider) => provider is SubtitleOverview;

  @override
  ServiceResult<List<SubtitleSummary>> read(SubtitleProvider provider) async =>
      switch (await (provider as SubtitleOverview).summary()) {
        Ok(:final value) => Ok([value]),
        Err(:final error) => Err(error),
      };
}
