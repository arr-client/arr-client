library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/today.dart';
import '../home/dashboard/dashboard_logic.dart' show percentOf;
import '../home/home_section.dart';
import 'chart_card.dart';
import 'collection_statistics_screen.dart' show CollectionHeading;
import 'group_chart.dart';
import 'indexer_statistics_logic.dart';
import 'statistics_data.dart';
import 'totals_block.dart';

class IndexerStatisticsScreen extends ConsumerStatefulWidget {
  const IndexerStatisticsScreen({required this.instanceId, super.key});

  final String instanceId;

  @override
  ConsumerState<IndexerStatisticsScreen> createState() =>
      _IndexerStatisticsScreenState();
}

class _IndexerStatisticsScreenState
    extends ConsumerState<IndexerStatisticsScreen> {
  var _period = StatisticsPeriod.month;

  IndexerStatisticsKey get _key => (
    instanceId: widget.instanceId,
    today: ref.read(todayProvider),
    days: _period.days,
  );

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final id = widget.instanceId;
    final active = ref.watch(
      scopeProvider.select((scope) => scope?.instance(id)),
    );
    final key = (
      instanceId: id,
      today: ref.watch(todayProvider),
      days: _period.days,
    );
    final answers = ref.watch(statisticsIndexersProvider(key));
    final report = answers?.firstOrNull?.value?.firstOrNull;
    final provider = active?.capability(CapabilityKind.indexerSearch);
    final open = provider is IndexerStatistics
        ? (int indexerId) =>
              () => unawaited(
                context.push<void>(provider.indexerRoute(indexerId).location),
              )
        : null;

    Future<void> refresh() =>
        ref.read(statisticsIndexersProvider(_key).notifier).reload();

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.statsTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.homeRefresh,
            onPressed: () => unawaited(refresh()),
          ),
        ],
      ),
      body: active == null
          ? Center(child: Text(strings.servicePageGone))
          : LayoutBuilder(
              builder: (context, constraints) {
                final margin = screenMargin(constraints.maxWidth);
                return RefreshIndicator(
                  onRefresh: refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: margin),
                        child: Text(
                          active.instance.name,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(margin, 8, margin, 8),
                        child: Semantics(
                          container: true,
                          explicitChildNodes: true,
                          label: strings.statsRangeLabel,
                          child: Wrap(
                            spacing: 8,
                            children: [
                              for (final period in StatisticsPeriod.values)
                                WrappingChip.choice(
                                  label: strings.statsRangeDays(period.days),
                                  selected: _period == period,
                                  onSelected: (_) =>
                                      setState(() => _period = period),
                                ),
                            ],
                          ),
                        ),
                      ),
                      ListTileTheme.merge(
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: margin,
                        ),
                        child: Column(
                          children: homeServiceStates(
                            context,
                            answers ?? const [],
                            onRetry: (_) => unawaited(refresh()),
                          ),
                        ),
                      ),
                      if (report != null)
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: margin),
                          child: _Content(
                            summary: IndexerStatsSummary.of(report.indexers),
                            apps: appRows(report.apps),
                            open: open,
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

typedef _Open = VoidCallback Function(int indexerId)?;

class _Content extends StatelessWidget {
  const _Content({
    required this.summary,
    required this.apps,
    required this.open,
  });

  final IndexerStatsSummary summary;
  final List<AppRow> apps;
  final _Open open;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    if (summary.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(strings.indexerStatsEmpty),
          _AppsChart(apps: apps),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CollectionHeading(strings.statsTotalsHeading),
        _Totals(summary: summary),
        CollectionHeading(strings.indexerStatsHeadingAttention),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(_thresholds(context)),
        ),
        _Attention(summary: summary, open: open),
        const SizedBox(height: 16),
        _QueriesChart(summary: summary, open: open),
        _AppsChart(apps: apps),
        _FailuresChart(summary: summary, open: open),
        _ResponseChart(summary: summary, open: open),
      ],
    );
  }
}

String _time(BuildContext context, int ms) {
  final strings = AppLocalizations.of(context);
  if (ms < 1000) return strings.indexerStatsMilliseconds(ms);
  final tenths = (ms / 100).round();
  final text = tenths % 10 == 0 ? '${tenths ~/ 10}' : '${tenths / 10}';
  return strings.indexerStatsSeconds(text);
}

String _thresholds(BuildContext context) => AppLocalizations.of(context)
    .indexerStatsThresholds(
      percentText(context, failingPercent),
      _time(context, slowResponseMs),
    );

String _name(IndexerRow row) => serverText(row.name) ?? '';

String _openLabel(BuildContext context, IndexerRow row) =>
    AppLocalizations.of(context).indexerStatsOpenIndexer(_name(row));

class _Totals extends StatelessWidget {
  const _Totals({required this.summary});

  final IndexerStatsSummary summary;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return StatTileGrid(
      tiles: [
        StatTile(
          tone: ItemState.downloading,
          icon: Icons.manage_search,
          label: strings.indexerStatsTileQueries,
          value: summary.queries,
          detail: strings.indexerStatsTileQueriesDetail(summary.rows.length),
        ),
        StatTile(
          tone: ItemState.downloaded,
          icon: Icons.download_done_outlined,
          label: strings.indexerStatsTileGrabs,
          value: summary.grabs,
          detail: strings.indexerStatsTileGrabsDetail,
        ),
        StatTile(
          tone: summary.failures == 0
              ? ItemState.downloaded
              : ItemState.missing,
          icon: summary.failures == 0
              ? ItemState.downloaded.stateIcon
              : ItemState.missing.stateIcon,
          label: strings.indexerStatsTileFailures,
          value: summary.failures,
          detail: strings.indexerStatsTileFailuresDetail(
            percentText(context, summary.failurePercent),
          ),
        ),
        StatTile(
          tone: ItemState.needsAttention,
          icon: Icons.timer_outlined,
          label: strings.indexerStatsTileResponse,
          text: _time(context, summary.averageResponseMs),
          detail: strings.indexerStatsTileResponseDetail,
        ),
      ],
    );
  }
}

class _Attention extends StatelessWidget {
  const _Attention({required this.summary, required this.open});

  final IndexerStatsSummary summary;
  final _Open open;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final failing = summary.mostFailing;
    final slowest = summary.slowest;
    final grabbed = summary.mostGrabbed;
    return StatTileGrid(
      tiles: [
        if (failing != null)
          StatTile(
            tone: failing.failing ? ItemState.missing : ItemState.partial,
            icon: failing.failing
                ? Icons.error_outline
                : Icons.warning_amber_outlined,
            label: strings.indexerStatsTileMostFailing,
            text: _name(failing),
            open: open?.call(failing.id),
            hint: _openLabel(context, failing),
            detail: strings.indexerStatsMostFailingDetail(
              failing.failing ? 'failing' : 'some',
              percentText(context, failing.failurePercent),
              failing.failures,
              failing.tries,
            ),
          ),
        if (slowest != null)
          StatTile(
            tone: slowest.slow
                ? ItemState.needsAttention
                : ItemState.unmonitored,
            icon: slowest.slow ? Icons.hourglass_bottom : Icons.timer_outlined,
            label: strings.indexerStatsTileSlowest,
            text: _name(slowest),
            open: open?.call(slowest.id),
            hint: _openLabel(context, slowest),
            detail: strings.indexerStatsSlowestDetail(
              slowest.slow ? 'slow' : 'ok',
              _time(context, slowest.stat.averageResponseMs),
            ),
          ),
        if (grabbed != null)
          StatTile(
            tone: ItemState.downloaded,
            icon: Icons.download_done_outlined,
            label: strings.indexerStatsTileMostGrabbed,
            text: _name(grabbed),
            open: open?.call(grabbed.id),
            hint: _openLabel(context, grabbed),
            detail: strings.indexerStatsMostGrabbedDetail(grabbed.stat.grabs),
          ),
      ],
    );
  }
}

List<IndexerRow> _top(List<IndexerRow> rows) =>
    rows.take(indexerChartLimit).toList();

String? _cutNote(BuildContext context, List<IndexerRow> rows) =>
    rows.length > indexerChartLimit
    ? AppLocalizations.of(context).indexerStatsTopNote(indexerChartLimit)
    : null;

String _noteWithThresholds(BuildContext context, List<IndexerRow> rows) =>
    [?_cutNote(context, rows), _thresholds(context)].join(' ');

class _QueriesChart extends StatelessWidget {
  const _QueriesChart({required this.summary, required this.open});

  final IndexerStatsSummary summary;
  final _Open open;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final palette = ChartPalette.ofContext(context);
    final rows = summary.byQueries();
    return ChartCard(
      title: strings.indexerStatsChartQueries,
      note: _cutNote(context, rows),
      chart: GroupBars(
        slices: [
          for (final row in _top(rows))
            ChartSlice(
              label: _name(row),
              count: row.attempts + row.stat.grabs,
              share: '',
              color: palette.at(0),
              valueText: strings.indexerStatsValueQueries(
                row.attempts,
                row.stat.grabs,
              ),
              open: open?.call(row.id),
              openLabel: _openLabel(context, row),
            ),
        ],
      ),
      columns: [
        strings.statsColName,
        strings.indexerStatsColQueries,
        strings.indexerStatsColGrabs,
      ],
      rows: [
        for (final row in rows)
          [
            _name(row),
            countText(context, row.attempts),
            countText(context, row.stat.grabs),
          ],
      ],
    );
  }
}

class _AppsChart extends StatelessWidget {
  const _AppsChart({required this.apps});

  final List<AppRow> apps;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final palette = ChartPalette.ofContext(context);
    if (apps.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Text(strings.indexerStatsNoApps),
      );
    }
    String name(AppRow row) =>
        serverText(row.name) ?? strings.indexerStatsAppUnknown;
    return ChartCard(
      title: strings.indexerStatsChartApps,
      note: apps.length > indexerChartLimit
          ? strings.indexerStatsTopNote(indexerChartLimit)
          : null,
      chart: GroupBars(
        slices: [
          for (final (index, row) in apps.take(indexerChartLimit).indexed)
            ChartSlice(
              label: name(row),
              count: row.queries + row.grabs,
              share: '',
              color: palette.at(index),
              valueText: strings.indexerStatsValueQueries(
                row.queries,
                row.grabs,
              ),
            ),
        ],
      ),
      columns: [
        strings.indexerStatsColApp,
        strings.indexerStatsColQueries,
        strings.indexerStatsColGrabs,
      ],
      rows: [
        for (final row in apps)
          [
            name(row),
            countText(context, row.queries),
            countText(context, row.grabs),
          ],
      ],
    );
  }
}

class _FailuresChart extends StatelessWidget {
  const _FailuresChart({required this.summary, required this.open});

  final IndexerStatsSummary summary;
  final _Open open;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final rows = summary.byFailure();
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Text(strings.indexerStatsNoFailures),
      );
    }
    return ChartCard(
      title: strings.indexerStatsChartFailures,
      note: _noteWithThresholds(context, rows),
      chart: GroupBars(
        slices: [
          for (final row in _top(rows))
            ChartSlice(
              label: _name(row),
              count: row.failures * 1000 ~/ row.tries + 1,
              share: '',
              color: row.failing
                  ? colors.missing.accent
                  : colors.partial.accent,
              valueText: strings.indexerStatsValueFailure(
                row.failing ? 'failing' : 'some',
                percentText(context, row.failurePercent),
                row.failures,
                row.tries,
              ),
              open: open?.call(row.id),
              openLabel: _openLabel(context, row),
            ),
        ],
      ),
      columns: [
        strings.statsColName,
        strings.indexerStatsColFailed,
        strings.indexerStatsColRate,
      ],
      rows: [
        for (final row in rows)
          [
            _name(row),
            countText(context, row.failures),
            percentText(context, percentOf(row.failures, row.tries)),
          ],
      ],
    );
  }
}

class _ResponseChart extends StatelessWidget {
  const _ResponseChart({required this.summary, required this.open});

  final IndexerStatsSummary summary;
  final _Open open;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final palette = ChartPalette.ofContext(context);
    final rows = summary.bySpeed();
    if (rows.isEmpty) return const SizedBox.shrink();
    return ChartCard(
      title: strings.indexerStatsChartResponse,
      note: _noteWithThresholds(context, rows),
      chart: GroupBars(
        slices: [
          for (final row in _top(rows))
            ChartSlice(
              label: _name(row),
              count: row.stat.averageResponseMs + 1,
              share: '',
              color: row.slow ? colors.needsAttention.accent : palette.at(0),
              valueText: strings.indexerStatsValueResponse(
                row.slow ? 'slow' : 'ok',
                _time(context, row.stat.averageResponseMs),
              ),
              open: open?.call(row.id),
              openLabel: _openLabel(context, row),
            ),
        ],
      ),
      columns: [
        strings.statsColName,
        strings.indexerStatsColAverage,
        strings.indexerStatsColQueries,
      ],
      rows: [
        for (final row in rows)
          [
            _name(row),
            _time(context, row.stat.averageResponseMs),
            countText(context, row.stat.queries),
          ],
      ],
    );
  }
}
