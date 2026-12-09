library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../calendar/today.dart';
import '../../statistics/statistics_data.dart';
import '../home_section.dart';
import 'indexer_board_data.dart';
import 'movie_stats_block.dart';

List<Widget> indexerDashboard(String instanceId) => [
  IndexersBlock(instanceId: instanceId),
  LastDayBlock(instanceId: instanceId),
];

class IndexersBlock extends ConsumerWidget {
  const IndexersBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final provider = indexerBoardProvider(instanceId);
    final answers = ref.watch(provider);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final indexers = answers.first.value;
    final now = ref.read(clockProvider)();
    return HomeSection(
      title: strings.indexerBoardHeading,
      children: [
        ...homeServiceStates(
          context,
          answers,
          onRetry: (id) =>
              unawaited(ref.read(provider.notifier).reload(instanceId: id)),
        ),
        if (indexers != null) _Counts(counts: IndexerCounts.of(indexers, now)),
      ],
    );
  }
}

class _Counts extends StatelessWidget {
  const _Counts({required this.counts});

  final IndexerCounts counts;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return CountGrid(
      tiles: [
        CountTile(
          state: ItemState.downloaded,
          icon: Icons.check_circle_outline,
          label: strings.indexerBoardOn,
          count: counts.on,
        ),
        CountTile(
          state: ItemState.needsAttention,
          icon: Icons.pause_circle_outline,
          label: strings.indexerBoardPaused,
          count: counts.paused,
        ),
        CountTile(
          state: ItemState.unmonitored,
          icon: Icons.power_settings_new,
          label: strings.indexerBoardOff,
          count: counts.off,
        ),
      ],
    );
  }
}

class LastDayBlock extends ConsumerWidget {
  const LastDayBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final provider = statisticsIndexersProvider(
      lastDayKey(instanceId, ref.watch(todayProvider)),
    );
    final answers = ref.watch(provider);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final stats = answers.first.value;
    return HomeSection(
      title: strings.indexerBoardDayHeading,
      children: [
        ...homeServiceStates(
          context,
          answers,
          onRetry: (id) =>
              unawaited(ref.read(provider.notifier).reload(instanceId: id)),
        ),
        if (stats != null) _Day(counts: DayCounts.of(stats)),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.counts});

  final DayCounts counts;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return CountGrid(
      tiles: [
        CountTile(
          icon: Icons.travel_explore,
          label: strings.indexerBoardQueries,
          count: counts.queries,
        ),
        CountTile(
          icon: Icons.download_outlined,
          label: strings.indexerBoardGrabs,
          count: counts.grabs,
        ),
      ],
    );
  }
}
