library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../calendar/today.dart';
import '../home_section.dart';
import 'dashboard_data.dart';
import 'dashboard_logic.dart';

class WeekBlock extends ConsumerWidget {
  const WeekBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final key = weekKeyOf(today, firstWeekdayIndex(context), instanceId);
    final provider = weekEventsProvider(key);
    final answers = ref.watch(provider);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final answer = answers.first;
    final events = answer.value;
    final stats = events == null
        ? null
        : WeekStats.of(events, ref.read(clockProvider)(), key.from);

    return HomeSection(
      title: strings.dashboardThisWeek,
      children: [
        ...homeServiceStates(
          context,
          answers,
          onRetry: (id) =>
              unawaited(ref.read(provider.notifier).reload(instanceId: id)),
        ),
        if (stats != null) _Week(stats: stats, today: today),
      ],
    );
  }
}

class _Week extends StatelessWidget {
  const _Week({required this.stats, required this.today});

  final WeekStats stats;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final margin =
        ListTileTheme.of(context).contentPadding ??
        const EdgeInsets.symmetric(horizontal: 16);
    final summary = strings.dashboardWeekSummary(
      stats.aired,
      stats.downloaded,
      NumberFormat.percentPattern(Localizations.localeOf(context).toString())
          .format(stats.percentDownloaded / 100),
    );
    return Padding(
      padding: margin.add(const EdgeInsets.only(bottom: 8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardTiles(tiles: _tiles(context, stats)),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(summary, style: Theme.of(context).textTheme.bodyMedium),
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(child: _SplitBar(stats: stats)),
          const SizedBox(height: 16),
          ExcludeSemantics(
            child: _Days(stats: stats, today: today),
          ),
          const SizedBox(height: 8),
          const _Legend(),
        ],
      ),
    );
  }
}

List<Widget> _tiles(BuildContext context, WeekStats stats) {
  final strings = AppLocalizations.of(context);
  return [
    DashboardStat(
      state: ItemState.unreleased,
      icon: Icons.live_tv_outlined,
      label: strings.dashboardStatAired,
      count: stats.aired,
    ),
    DashboardStat(
      state: ItemState.downloaded,
      icon: ItemState.downloaded.stateIcon,
      label: strings.dashboardStatDownloaded,
      count: stats.downloaded,
    ),
    DashboardStat(
      state: ItemState.missing,
      icon: ItemState.missing.stateIcon,
      label: strings.dashboardStatMissing,
      count: stats.missing,
    ),
  ];
}

class DashboardTiles extends StatelessWidget {
  const DashboardTiles({required this.tiles, super.key});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        if (constraints.maxWidth >= 480 && scale <= 1.3) {
          return Row(
            children: [
              for (final (index, tile) in tiles.indexed) ...[
                if (index > 0) const SizedBox(width: 8),
                Expanded(child: tile),
              ],
            ],
          );
        }
        return Column(
          children: [
            for (final (index, tile) in tiles.indexed) ...[
              if (index > 0) const SizedBox(height: 8),
              tile,
            ],
          ],
        );
      },
    );
  }
}

class DashboardStat extends StatelessWidget {
  const DashboardStat({
    required this.state,
    required this.icon,
    required this.label,
    required this.count,
    super.key,
  });

  final ItemState state;
  final IconData icon;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final tone = state.tone(context);
    final theme = Theme.of(context);
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tone.container,
          borderRadius: BorderRadius.circular(12),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: tone.onContainer),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: MediaQuery.textScalerOf(context).scale(20),
                    color: tone.accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(label, style: theme.textTheme.titleMedium),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    NumberFormat.decimalPattern(
                      Localizations.localeOf(context).toString(),
                    ).format(count),
                    style: theme.textTheme.displaySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SplitBar extends StatelessWidget {
  const _SplitBar({required this.stats});

  final WeekStats stats;

  @override
  Widget build(BuildContext context) {
    final colors = ItemStateColors.ofContext(context);
    Widget segment(int count, Color color) => count <= 0
        ? const SizedBox.shrink()
        : Expanded(
            flex: count,
            child: Padding(
              padding: const EdgeInsets.only(right: 2),
              child: ColoredBox(color: color),
            ),
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        key: const ValueKey('week-split-bar'),
        height: 8,
        child: stats.aired == 0
            ? ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
              )
            : Row(
                children: [
                  segment(stats.downloaded, colors.downloaded.accent),
                  segment(stats.downloading, colors.downloading.accent),
                  segment(stats.onAir, colors.onAir.accent),
                  segment(stats.unmonitored, colors.unmonitored.accent),
                  segment(stats.missing, colors.missing.accent),
                ],
              ),
      ),
    );
  }
}

class _Days extends StatelessWidget {
  const _Days({required this.stats, required this.today});

  final WeekStats stats;
  final DateTime today;

  static const _barHeight = 72.0;

  @override
  Widget build(BuildContext context) {
    final colors = ItemStateColors.ofContext(context);
    final scheme = Theme.of(context).colorScheme;
    final material = MaterialLocalizations.of(context);
    final busiest = stats.busiestDay;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final day in stats.days)
          Expanded(
            child: Column(
              children: [
                SizedBox(
                  height: _barHeight,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      widthFactor: 0.5,
                      heightFactor: busiest == 0 ? 0 : day.aired / busiest,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: scheme.onSurfaceVariant,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            heightFactor: day.aired == 0
                                ? 0
                                : day.downloaded / day.aired,
                            widthFactor: 1,
                            child: ColoredBox(color: colors.downloaded.accent),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  material.narrowWeekdays[day.day.weekday % 7],
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: day.day == today ? FontWeight.w700 : null,
                    decoration: day.day == today
                        ? TextDecoration.underline
                        : null,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final scheme = Theme.of(context).colorScheme;
    Widget key(Widget swatch, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        swatch,
        const SizedBox(width: 6),
        Flexible(
          child: Text(text, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    );
    return ExcludeSemantics(
      child: Wrap(
        spacing: 16,
        runSpacing: 4,
        children: [
          key(
            SizedBox(
              width: 14,
              height: 14,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: scheme.onSurfaceVariant, width: 2),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            strings.dashboardLegendAired,
          ),
          key(
            SizedBox(
              width: 14,
              height: 14,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.downloaded.accent,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            strings.dashboardLegendDownloaded,
          ),
        ],
      ),
    );
  }
}
