library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/service_answer.dart';
import '../calendar/today.dart';
import '../home/home_section.dart';
import 'activity_block.dart';
import 'composition_block.dart';
import 'statistics_data.dart';
import 'statistics_logic.dart';
import 'totals_block.dart';

class StatisticsScreen extends ConsumerStatefulWidget {
  const StatisticsScreen({required this.instanceId, super.key});

  final String instanceId;

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  var _range = ActivityRange.month;

  Future<void> _refresh(StatisticsKey key) => Future.wait([
    ref.read(statisticsSeriesProvider(key.instanceId).notifier).reload(),
    ref.read(statisticsOptionsProvider(key.instanceId).notifier).reload(),
    ref.read(statisticsAiredProvider(key).notifier).reload(),
    ref.read(statisticsHistoryProvider(key).notifier).reload(),
  ]);

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final id = widget.instanceId;
    final active = ref.watch(
      scopeProvider.select((scope) => scope?.instance(id)),
    );
    final key = statisticsKeyOf(ref.watch(todayProvider), id);
    final series = ref.watch(statisticsSeriesProvider(id));
    final options = ref.watch(statisticsOptionsProvider(id));
    final aired = ref.watch(statisticsAiredProvider(key));
    final history = ref.watch(statisticsHistoryProvider(key));
    final theme = Theme.of(context);

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Semantics(
        header: true,
        child: Text(text, style: theme.textTheme.headlineSmall),
      ),
    );

    Widget notices<T>(ServiceAnswers<T>? answers, void Function() retry) =>
        Column(
          children: homeServiceStates(
            context,
            answers ?? const [],
            onRetry: (_) => retry(),
          ),
        );

    final library = series?.firstOrNull?.value;
    final stats = library == null
        ? null
        : LibraryStats.of(library.whereType<Series>());
    final events = aired?.firstOrNull?.value;
    final imports = history?.firstOrNull?.value;
    final activity = ActivityStats.of(
      range: _range,
      now: ref.read(clockProvider)(),
      events: events,
      history: imports,
    );
    final names = options?.firstOrNull?.value ?? const <ServerOption>[];
    Map<int, String> named(ServerOptionKind kind) => {
      for (final option in names)
        if (option.kind == kind) option.id: option.label,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.statsTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.homeRefresh,
            onPressed: () => unawaited(_refresh(key)),
          ),
        ],
      ),
      body: active == null
          ? Center(child: Text(strings.servicePageGone))
          : LayoutBuilder(
              builder: (context, constraints) {
                final margin = screenMargin(constraints.maxWidth);
                return RefreshIndicator(
                  onRefresh: () => _refresh(key),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.symmetric(vertical: 16),
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: margin),
                        child: Text(
                          active.instance.name,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      ListTileTheme.merge(
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: margin,
                        ),
                        child: Column(
                          children: [
                            notices(
                              series,
                              () => unawaited(
                                ref
                                    .read(statisticsSeriesProvider(id).notifier)
                                    .reload(),
                              ),
                            ),
                            notices(
                              aired,
                              () => unawaited(
                                ref
                                    .read(statisticsAiredProvider(key).notifier)
                                    .reload(),
                              ),
                            ),
                            notices(
                              history,
                              () => unawaited(
                                ref
                                    .read(
                                      statisticsHistoryProvider(key).notifier,
                                    )
                                    .reload(),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: margin),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (stats != null) ...[
                              heading(strings.statsTotalsHeading),
                              if (stats.seriesCount == 0)
                                Text(strings.statsEmptyLibrary)
                              else
                                TotalsBlock(stats: stats),
                            ],
                            if (events != null || imports != null) ...[
                              const SizedBox(height: 16),
                              heading(strings.statsActivityHeading),
                              ActivityBlock(
                                stats: activity,
                                showAired: events != null,
                                showSize: imports != null,
                                onRange: (range) =>
                                    setState(() => _range = range),
                              ),
                            ],
                            if (stats != null && stats.seriesCount > 0) ...[
                              const SizedBox(height: 16),
                              heading(strings.statsLibraryHeading),
                              CompositionBlock(
                                stats: stats,
                                profiles: named(
                                  ServerOptionKind.qualityProfile,
                                ),
                                tags: named(ServerOptionKind.tag),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
