library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../calendar/service_answer.dart';
import '../../calendar/service_read_notifier.dart';
import '../../calendar/today.dart';
import '../../statistics/indexer_statistics_logic.dart';

final indexerBoardProvider = NotifierProvider.autoDispose
    .family<_IndexersRead, ServiceAnswers<Indexer>?, String>(_IndexersRead.new);

const lastWindow = Duration(hours: 24);

final lastDayProvider = NotifierProvider.autoDispose
    .family<_LastDayRead, ServiceAnswers<IndexerStat>?, String>(
      _LastDayRead.new,
    );

class _LastDayRead
    extends ServiceReadNotifier<IndexerSearchProvider, IndexerStat> {
  _LastDayRead(this.instanceId);

  final String instanceId;

  @override
  CapabilityKind<IndexerSearchProvider> get kind =>
      CapabilityKind.indexerSearch;

  @override
  bool asks(ActiveInstance active) => active.instance.id == instanceId;

  @override
  bool offers(IndexerSearchProvider provider) => provider is IndexerStatistics;

  @override
  ServiceResult<List<IndexerStat>> read(IndexerSearchProvider provider) {
    final now = ref.read(clockProvider)();
    return (provider as IndexerStatistics).indexerStatistics(
      from: now.subtract(lastWindow),
      to: now,
    );
  }
}

class _IndexersRead
    extends ServiceReadNotifier<IndexerSearchProvider, Indexer> {
  _IndexersRead(this.instanceId);

  final String instanceId;

  @override
  CapabilityKind<IndexerSearchProvider> get kind =>
      CapabilityKind.indexerSearch;

  @override
  bool asks(ActiveInstance active) => active.instance.id == instanceId;

  @override
  ServiceResult<List<Indexer>> read(IndexerSearchProvider provider) =>
      provider.indexers();
}

final class IndexerCounts {
  const IndexerCounts({
    required this.on,
    required this.off,
    required this.paused,
  });

  factory IndexerCounts.of(List<Indexer> indexers, DateTime now) {
    var on = 0;
    var off = 0;
    var paused = 0;
    for (final indexer in indexers) {
      final until = indexer.failureUntil;
      if (!indexer.enabled) {
        off++;
      } else if (until != null && until.isAfter(now)) {
        paused++;
      } else {
        on++;
      }
    }
    return IndexerCounts(on: on, off: off, paused: paused);
  }

  final int on;
  final int off;
  final int paused;
}

final class DayCounts {
  const DayCounts({required this.queries, required this.grabs});

  factory DayCounts.of(List<IndexerStat> stats) {
    final summary = IndexerStatsSummary.of(stats);
    return DayCounts(queries: summary.queries, grabs: summary.grabs);
  }

  final int queries;
  final int grabs;
}
