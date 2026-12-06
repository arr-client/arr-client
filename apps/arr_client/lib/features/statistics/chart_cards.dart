library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../home/dashboard/dashboard_logic.dart' show percentOf;
import 'chart_card.dart';
import 'chart_parts.dart';
import 'statistics_logic.dart';
import 'totals_block.dart';

Part statPart(
  BuildContext context,
  String label,
  int count,
  IconData icon,
  StateTone tone,
  int of,
) => Part(
  label: label,
  count: count,
  icon: icon,
  tone: tone,
  share: percentText(context, of == 0 ? 0 : percentOf(count, of)),
);

Widget partsCard(BuildContext context, String title, List<Part> parts) {
  final strings = AppLocalizations.of(context);
  final shown = [
    for (final p in parts)
      if (p.count > 0) p,
  ];
  return ChartCard(
    title: title,
    summary: strings.statsCompositionSummary(
      title,
      [for (final p in shown) strings.statsPart(p.label, p.count)].join(', '),
    ),
    chart: CompositionChart(parts: shown),
    columns: [
      strings.statsColName,
      strings.statsColCount,
      strings.statsColShare,
    ],
    rows: [
      for (final p in shown) [p.label, countText(context, p.count), p.share],
    ],
  );
}

Widget rankedCard(
  BuildContext context, {
  required String title,
  required List<StatGroup> groups,
  required String Function(Object key) name,
  required String Function(int count, String size) value,
  required String countHeading,
}) {
  if (groups.isEmpty) return const SizedBox.shrink();
  final strings = AppLocalizations.of(context);
  final colors = ItemStateColors.ofContext(context);
  final cycle = [
    colors.downloading,
    colors.unreleased,
    colors.partial,
    colors.needsAttention,
    colors.onAir,
    colors.downloaded,
  ];
  final cut = groups.any((group) => group.key == otherGroup);
  final biggest = groups.fold(0, (most, g) => g.count > most ? g.count : most);
  final lines = [
    for (final group in groups)
      (
        label: group.key == otherGroup ? strings.statsOther : name(group.key),
        value: value(group.count, formatBytes(context, group.size)),
        group: group,
      ),
  ];
  return ChartCard(
    title: title,
    summary: strings.statsCompositionSummary(
      cut ? strings.statsTopAndOther(title, topGroupLimit) : title,
      [
        for (final line in lines)
          strings.statsGroupSentence(line.label, line.value),
      ].join('; '),
    ),
    chart: RankedChart(
      rows: [
        for (final (index, line) in lines.indexed)
          RankedRow(
            label: line.label,
            value: line.value,
            fraction: biggest == 0 ? 0 : line.group.count / biggest,
            tone: lines[index].group.key == otherGroup
                ? colors.unmonitored
                : cycle[index % cycle.length],
          ),
      ],
    ),
    columns: [
      cut ? strings.statsColNameTop(topGroupLimit) : strings.statsColName,
      countHeading,
      strings.statsColSize,
    ],
    rows: [
      for (final line in lines)
        [
          line.label,
          countText(context, line.group.count),
          formatBytes(context, line.group.size),
        ],
    ],
  );
}
