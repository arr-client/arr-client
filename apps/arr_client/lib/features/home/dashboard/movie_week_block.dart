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
import 'movie_logic.dart';
import 'week_block.dart';

const _barOrder = [
  ItemState.downloaded,
  ItemState.downloading,
  ItemState.needsAttention,
  ItemState.unreleased,
  ItemState.unmonitored,
  ItemState.missing,
];

class MovieWeekBlock extends ConsumerWidget {
  const MovieWeekBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final key = weekKeyOf(today, firstWeekdayIndex(context), instanceId);
    final provider = weekEventsProvider(key);
    final answers = ref.watch(provider);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final events = answers.first.value;
    return HomeSection(
      title: strings.dashboardThisWeek,
      children: [
        ...homeServiceStates(
          context,
          answers,
          onRetry: (id) =>
              unawaited(ref.read(provider.notifier).reload(instanceId: id)),
        ),
        if (events != null)
          _Week(week: MovieWeek.of(events, today, key.from), today: today),
      ],
    );
  }
}

class _Week extends StatelessWidget {
  const _Week({required this.week, required this.today});

  final MovieWeek week;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final margin =
        ListTileTheme.of(context).contentPadding ??
        const EdgeInsets.symmetric(horizontal: 16);
    final summary = strings.movieDashWeekSummary(
      week.released,
      week.downloaded,
      NumberFormat.percentPattern(Localizations.localeOf(context).toString())
          .format(week.percentDownloaded / 100),
    );
    return Padding(
      padding: margin.add(const EdgeInsets.only(bottom: 8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardTiles(
            tiles: [
              DashboardStat(
                state: ItemState.downloaded,
                icon: ItemState.downloaded.stateIcon,
                label: strings.dashboardStatDownloaded,
                count: week.downloaded,
              ),
              DashboardStat(
                state: ItemState.missing,
                icon: ItemState.missing.stateIcon,
                label: strings.dashboardStatMissing,
                count: week.missing,
              ),
              DashboardStat(
                state: ItemState.unreleased,
                icon: ItemState.unreleased.stateIcon,
                label: strings.movieDashStatComing,
                count: week.coming,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(summary, style: theme.textTheme.bodyMedium),
                if (week.coming > 0)
                  Text(
                    strings.movieDashWeekComing(week.coming),
                    style: theme.textTheme.bodyMedium,
                  ),
                if (week.kind(CalendarDateKind.inCinemas) +
                        week.kind(CalendarDateKind.digitalRelease) +
                        week.kind(CalendarDateKind.physicalRelease) >
                    0)
                  Text(
                    strings.movieDashWeekKinds(
                      week.kind(CalendarDateKind.inCinemas),
                      week.kind(CalendarDateKind.digitalRelease),
                      week.kind(CalendarDateKind.physicalRelease),
                    ),
                    style: theme.textTheme.bodyMedium,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(child: _SplitBar(week: week)),
          const SizedBox(height: 16),
          ExcludeSemantics(
            child: _Days(week: week, today: today),
          ),
          const SizedBox(height: 8),
          _Legend(week: week),
        ],
      ),
    );
  }
}

class _SplitBar extends StatelessWidget {
  const _SplitBar({required this.week});

  final MovieWeek week;

  @override
  Widget build(BuildContext context) {
    final colors = ItemStateColors.ofContext(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        key: const ValueKey('movie-week-split-bar'),
        height: 8,
        child: week.total == 0
            ? ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
              )
            : Row(
                children: [
                  for (final state in _barOrder)
                    if (week.count(state) > 0)
                      Expanded(
                        flex: week.count(state),
                        child: Padding(
                          padding: const EdgeInsets.only(right: 2),
                          child: ColoredBox(color: colors.of(state).accent),
                        ),
                      ),
                ],
              ),
      ),
    );
  }
}

class _Days extends StatelessWidget {
  const _Days({required this.week, required this.today});

  final MovieWeek week;
  final DateTime today;

  static const _barHeight = 72.0;

  @override
  Widget build(BuildContext context) {
    final colors = ItemStateColors.ofContext(context);
    final scheme = Theme.of(context).colorScheme;
    final material = MaterialLocalizations.of(context);
    final busiest = week.busiestDay;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final day in week.days)
          Expanded(
            child: Column(
              children: [
                SizedBox(
                  height: _barHeight,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      widthFactor: 0.5,
                      heightFactor: busiest == 0 ? 0 : day.total / busiest,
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
                            heightFactor: day.total == 0
                                ? 0
                                : day.downloaded / day.total,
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
  const _Legend({required this.week});

  final MovieWeek week;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.bodySmall;
    Widget key(Widget swatch, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        swatch,
        const SizedBox(width: 6),
        Flexible(child: Text(text, style: style)),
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
            strings.movieDashLegendReleases,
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
          for (final state in _barOrder)
            if (week.count(state) > 0)
              key(
                SizedBox(
                  width: 14,
                  height: 14,
                  child: ColoredBox(color: colors.of(state).accent),
                ),
                '${state.stateLabel(ui)} ${week.count(state)}',
              ),
        ],
      ),
    );
  }
}
