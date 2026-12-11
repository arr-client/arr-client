library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../calendar/service_answer.dart';
import '../../calendar/service_read_notifier.dart';

final clientBoardProvider = NotifierProvider.autoDispose
    .family<_SummaryRead, ServiceAnswers<ClientSummary>?, String>(
      _SummaryRead.new,
    );

class _SummaryRead
    extends ServiceReadNotifier<DownloadProgressProvider, ClientSummary> {
  _SummaryRead(this.instanceId);

  final String instanceId;

  @override
  CapabilityKind<DownloadProgressProvider> get kind =>
      CapabilityKind.downloadProgress;

  @override
  bool asks(ActiveInstance active) => active.instance.id == instanceId;

  @override
  bool offers(DownloadProgressProvider provider) =>
      provider is TorrentClientOverview;

  @override
  ServiceResult<List<ClientSummary>> read(
    DownloadProgressProvider provider,
  ) async => switch (await (provider as TorrentClientOverview).summary()) {
    Ok(:final value) => Ok([value]),
    Err(:final error) => Err(error),
  };
}
