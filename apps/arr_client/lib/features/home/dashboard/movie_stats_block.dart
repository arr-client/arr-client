library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../statistics/statistics_data.dart';
import '../home_section.dart';
import 'movie_logic.dart';

class MovieStatsBlock extends ConsumerWidget {
  const MovieStatsBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final provider = statisticsSeriesProvider(instanceId);
    final answers = ref.watch(provider);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final library = answers.first.value;
    return HomeSection(
      title: strings.movieDashStatsHeading,
      children: [
        ...homeServiceStates(
          context,
          answers,
          onRetry: (id) =>
              unawaited(ref.read(provider.notifier).reload(instanceId: id)),
        ),
        if (library != null) _Counts(stats: MovieStats.of(library)),
      ],
    );
  }
}

class _Counts extends StatelessWidget {
  const _Counts({required this.stats});

  final MovieStats stats;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final tiles = [
      CountTile(
        icon: Icons.movie_outlined,
        label: strings.movieDashStatMovies,
        count: stats.movies,
      ),
      CountTile(
        icon: Icons.bookmark_outline,
        label: strings.movieDashStatMonitored,
        count: stats.monitored,
      ),
      CountTile(
        state: ItemState.downloaded,
        label: strings.movieDashStatOnDisk,
        count: stats.onDisk,
        detail: strings.movieDashStatOnDiskSize(
          formatBytes(context, stats.sizeOnDisk),
        ),
      ),
      CountTile(
        state: ItemState.missing,
        label: strings.movieDashStatMissing,
        count: stats.missing,
      ),
      CountTile(
        state: ItemState.downloading,
        label: strings.movieDashStatDownloading,
        count: stats.downloading,
      ),
    ];
    return CountGrid(tiles: tiles);
  }
}

class CountGrid extends StatelessWidget {
  const CountGrid({required this.tiles, super.key});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    final margin =
        ListTileTheme.of(context).contentPadding ??
        const EdgeInsets.symmetric(horizontal: 16);
    return Padding(
      padding: margin.add(const EdgeInsets.only(bottom: 8)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final columns = constraints.maxWidth >= 300 && scale <= 1.3 ? 2 : 1;
          final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tile in tiles) SizedBox(width: width, child: tile),
            ],
          );
        },
      ),
    );
  }
}

class CountTile extends StatelessWidget {
  const CountTile({
    required this.label,
    required this.count,
    this.state,
    this.icon,
    this.detail,
    this.onTap,
    this.tapHint,
    super.key,
  });

  final ItemState? state;
  final IconData? icon;
  final String label;
  final int count;
  final String? detail;
  final VoidCallback? onTap;
  final String? tapHint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = state?.tone(context);
    final background =
        tone?.container ?? theme.colorScheme.surfaceContainerHigh;
    final text = tone?.onContainer ?? theme.colorScheme.onSurface;
    final accent = tone?.accent ?? theme.colorScheme.onSurfaceVariant;
    final tap = onTap;
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: text),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  icon ?? state!.stateIcon,
                  size: MediaQuery.textScalerOf(context).scale(20),
                  color: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      NumberFormat.decimalPattern(
                        Localizations.localeOf(context).toString(),
                      ).format(count),
                      style: theme.textTheme.headlineSmall,
                    ),
                    Text(label, style: theme.textTheme.titleSmall),
                    if (detail != null)
                      Text(detail!, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              if (tap != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.chevron_right,
                    size: MediaQuery.textScalerOf(context).scale(20),
                    color: accent,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return MergeSemantics(
      child: Semantics(
        button: tap != null,
        onTapHint: tapHint,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: tap == null
              ? body
              : Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: tap,
                    child: body,
                  ),
                ),
        ),
      ),
    );
  }
}
