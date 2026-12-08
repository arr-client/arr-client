library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../home/dashboard/dashboard_logic.dart' show percentOf;
import 'chart_card.dart';
import 'chart_parts.dart';
import 'group_chart.dart';
import 'statistics_logic.dart';
import 'totals_block.dart';

Part statPart(
  BuildContext context,
  String label,
  int count,
  IconData icon,
  StateTone tone,
  int of, {
  VoidCallback? open,
  String? openLabel,
}) => Part(
  label: label,
  count: count,
  icon: icon,
  tone: tone,
  share: percentText(context, of == 0 ? 0 : percentOf(count, of)),
  open: open,
  openLabel: openLabel,
);

Widget partsCard(
  BuildContext context,
  String title,
  List<Part> parts, {
  required String countHeading,
}) {
  final strings = AppLocalizations.of(context);
  final shown = [
    for (final p in parts)
      if (p.count > 0) p,
  ];
  return ChartCard(
    title: title,
    chart: CompositionChart(parts: shown),
    columns: [strings.statsColName, countHeading, strings.statsColShare],
    rows: [
      for (final p in shown) [p.label, countText(context, p.count), p.share],
    ],
  );
}

final class StatLine {
  const StatLine({
    required this.label,
    required this.count,
    this.size,
    this.other = false,
    this.open,
    this.openLabel,
  });

  final String label;
  final int count;
  final int? size;
  final bool other;
  final VoidCallback? open;
  final String? openLabel;
}

List<StatGroup> collapseGroups(List<StatGroup> groups, int limit) {
  if (groups.length <= limit) return groups;
  final top = groups.take(limit).toList();
  final rest = groups.skip(limit);
  final already = top.where((group) => group.key == otherGroup).firstOrNull;
  var count = already?.count ?? 0;
  var files = already?.files ?? 0;
  var size = already?.size ?? 0;
  for (final group in rest) {
    count += group.count;
    files += group.files;
    size += group.size;
  }
  return [
    for (final group in top)
      if (group.key != otherGroup) group,
    StatGroup(key: otherGroup, count: count, files: files, size: size),
  ];
}

Widget linesCard(
  BuildContext context, {
  required String title,
  required List<StatLine> lines,
  required String countHeading,
  bool bars = false,
  bool cut = false,
}) {
  final shown = [
    for (final line in lines)
      if (line.count > 0) line,
  ];
  if (shown.isEmpty) return const SizedBox.shrink();
  final strings = AppLocalizations.of(context);
  final palette = ChartPalette.ofContext(context);
  final total = shown.fold(0, (sum, line) => sum + line.count);
  final sized = shown.every((line) => line.size != null);
  final slices = [
    for (final (index, line) in shown.indexed)
      ChartSlice(
        label: line.label,
        count: line.count,
        share: percentText(context, percentOf(line.count, total)),
        color: bars
            ? palette.at(0)
            : line.other
            ? palette.other
            : palette.at(index),
        open: line.open,
        openLabel: line.openLabel,
      ),
  ];
  return ChartCard(
    title: title,
    note: cut ? strings.statsTopNote(topGroupLimit) : null,
    chart: bars ? GroupBars(slices: slices) : GroupDonut(slices: slices),
    columns: [
      cut ? strings.statsColNameTop(topGroupLimit) : strings.statsColName,
      countHeading,
      sized ? strings.statsColSize : strings.statsColShare,
    ],
    rows: [
      for (final (index, line) in shown.indexed)
        [
          line.label,
          countText(context, line.count),
          sized ? formatBytes(context, line.size!) : slices[index].share,
        ],
    ],
  );
}

Widget rankedCard(
  BuildContext context, {
  required String title,
  required List<StatGroup> groups,
  required String Function(Object key) name,
  required String countHeading,
  required String Function(int count, String label) openLabel,
  VoidCallback? Function(Object key)? open,
  bool bars = false,
}) {
  if (groups.isEmpty) return const SizedBox.shrink();
  final strings = AppLocalizations.of(context);
  final shown = bars ? groups : collapseGroups(groups, topGroupLimit);
  final cut = !bars && shown.any((group) => group.key == otherGroup);
  return linesCard(
    context,
    title: title,
    countHeading: countHeading,
    bars: bars,
    cut: cut,
    lines: [
      for (final group in shown)
        () {
          final other = group.key == otherGroup;
          final label = other ? strings.statsOther : name(group.key);
          final tap = other ? null : open?.call(group.key);
          return StatLine(
            label: label,
            count: group.count,
            size: group.size,
            other: other,
            open: tap,
            openLabel: tap == null ? null : openLabel(group.count, label),
          );
        }(),
    ],
  );
}
