library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';

final class ChartSlice {
  const ChartSlice({
    required this.label,
    required this.count,
    required this.share,
    required this.color,
    this.open,
    this.openLabel,
    this.valueText,
  });

  final String? valueText;
  final String label;
  final int count;
  final String share;
  final Color color;
  final VoidCallback? open;
  final String? openLabel;
}

class GroupDonut extends StatelessWidget {
  const GroupDonut({required this.slices, super.key});

  final List<ChartSlice> slices;

  static const diameter = 168.0;

  @override
  Widget build(BuildContext context) {
    final legend = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final slice in slices) SliceRow(slice: slice)],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final beside = constraints.maxWidth >= 480 && scale <= 1.3;
        final ring = ExcludeSemantics(
          child: DonutRing(slices: slices, size: diameter),
        );
        if (beside) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ring,
              const SizedBox(width: 24),
              Expanded(child: legend),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: ring),
            const SizedBox(height: 12),
            legend,
          ],
        );
      },
    );
  }
}

List<double> sliceFractions(List<int> counts) {
  final total = counts.fold(0, (sum, count) => sum + count);
  return [for (final count in counts) total == 0 ? 0.0 : count / total];
}

int? sliceAt({
  required List<double> fractions,
  required Offset point,
  required double size,
}) {
  final centre = Offset(size / 2, size / 2);
  final delta = point - centre;
  final distance = delta.distance;
  if (distance > size / 2 || distance < size * 0.2) return null;
  var angle = math.atan2(delta.dy, delta.dx) + math.pi / 2;
  if (angle < 0) angle += 2 * math.pi;
  var start = 0.0;
  for (final (index, fraction) in fractions.indexed) {
    final end = start + fraction * 2 * math.pi;
    if (angle >= start && angle < end) return index;
    start = end;
  }
  return null;
}

class DonutRing extends StatelessWidget {
  const DonutRing({required this.slices, required this.size, super.key});

  final List<ChartSlice> slices;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fractions = sliceFractions([for (final s in slices) s.count]);
    final surface = Theme.of(context).colorScheme.surface;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
        final index = sliceAt(
          fractions: fractions,
          point: details.localPosition,
          size: size,
        );
        if (index != null) slices[index].open?.call();
      },
      child: CustomPaint(
        key: const ValueKey('donut'),
        size: Size.square(size),
        painter: DonutPainter(
          fractions: fractions,
          colors: [for (final s in slices) s.color],
          gap: surface,
        ),
      ),
    );
  }
}

class DonutPainter extends CustomPainter {
  const DonutPainter({
    required this.fractions,
    required this.colors,
    required this.gap,
  });

  final List<double> fractions;
  final List<Color> colors;
  final Color gap;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.24;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.width / 2 - stroke / 2,
    );
    var start = -math.pi / 2;
    for (final (index, fraction) in fractions.indexed) {
      final sweep = fraction * 2 * math.pi;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = colors[index];
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep;
    }
    if (fractions.where((fraction) => fraction > 0).length > 1) {
      var edge = -math.pi / 2;
      final divider = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = gap;
      final outer = size.width / 2;
      final inner = outer - stroke;
      final centre = size.center(Offset.zero);
      for (final fraction in fractions) {
        if (fraction > 0) {
          final direction = Offset(math.cos(edge), math.sin(edge));
          canvas.drawLine(
            centre + direction * inner,
            centre + direction * outer,
            divider,
          );
        }
        edge += fraction * 2 * math.pi;
      }
    }
  }

  @override
  bool shouldRepaint(DonutPainter old) =>
      !listEquals(old.fractions, fractions) ||
      !listEquals(old.colors, colors) ||
      old.gap != gap;
}

class SliceRow extends StatelessWidget {
  const SliceRow({required this.slice, super.key});

  final ChartSlice slice;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final open = slice.open;
    final value =
        slice.valueText ?? strings.statsShare(slice.count, slice.share);
    return Semantics(
      container: true,
      button: open != null,
      label: open == null
          ? strings.statsGroupSentence(slice.label, value)
          : slice.openLabel ?? slice.label,
      value: open == null ? null : value,
      onTap: open,
      excludeSemantics: true,
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: slice.color,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(slice.label, style: theme.textTheme.bodyLarge),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (open != null)
                  Icon(
                    Icons.chevron_right,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class GroupBars extends StatelessWidget {
  const GroupBars({required this.slices, super.key});

  final List<ChartSlice> slices;

  @override
  Widget build(BuildContext context) {
    final biggest = slices.fold(
      0,
      (most, s) => s.count > most ? s.count : most,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final slice in slices)
          BarRow(
            slice: slice,
            fraction: biggest == 0 ? 0 : slice.count / biggest,
          ),
      ],
    );
  }
}

class BarRow extends StatelessWidget {
  const BarRow({required this.slice, required this.fraction, super.key});

  final ChartSlice slice;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final open = slice.open;
    final large = MediaQuery.textScalerOf(context).scale(14) / 14 > 1.3;
    final value =
        slice.valueText ?? strings.statsShare(slice.count, slice.share);
    return Semantics(
      container: true,
      button: open != null,
      label: open == null
          ? strings.statsGroupSentence(slice.label, value)
          : slice.openLabel ?? slice.label,
      value: open == null ? null : value,
      onTap: open,
      excludeSemantics: true,
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (large) ...[
                  Text(slice.label, style: theme.textTheme.bodyLarge),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          value,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      if (open != null)
                        Icon(
                          Icons.chevron_right,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                    ],
                  ),
                ] else
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          slice.label,
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          value,
                          textAlign: TextAlign.end,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      if (open != null)
                        Icon(
                          Icons.chevron_right,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                    ],
                  ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 10,
                  child: CustomPaint(
                    painter: BarPainter(
                      fraction: fraction,
                      fill: slice.color,
                      track: theme.colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class BarPainter extends CustomPainter {
  const BarPainter({
    required this.fraction,
    required this.fill,
    required this.track,
  });

  final double fraction;
  final Color fill;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, radius),
      Paint()..color = track,
    );
    final width = size.width * fraction.clamp(0.02, 1);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, width, size.height), radius),
      Paint()..color = fill,
    );
  }

  @override
  bool shouldRepaint(BarPainter old) =>
      old.fraction != fraction || old.fill != fill || old.track != track;
}
