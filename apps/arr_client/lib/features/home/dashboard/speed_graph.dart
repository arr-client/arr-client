library;

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../statistics/chart_card.dart';
import '../home_section.dart';
import 'speed_window.dart';

class SpeedGraph extends ConsumerWidget {
  const SpeedGraph({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final window = ref.watch(speedWindowProvider(instanceId));
    if (!window.ready) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeNote(strings.clientSpeedCollecting),
          if (window.unreadable) HomeNote(strings.clientSpeedGap),
        ],
      );
    }
    final colors = ItemStateColors.ofContext(context);
    final theme = Theme.of(context);
    final minutes = window.minutes;
    final downNow = formatSpeed(context, window.nowDown);
    final upNow = formatSpeed(context, window.nowUp);
    final downHighest = formatSpeed(context, window.peakDown);
    final upHighest = formatSpeed(context, window.peakUp);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: ChartCard(
        title: strings.clientSpeedTitle,
        note: strings.clientSpeedNote,
        summary: [
          if (window.unreadable) ...[
            strings.clientSpeedDownAltLast(minutes, downNow, downHighest),
            strings.clientSpeedUpAltLast(minutes, upNow, upHighest),
          ] else ...[
            strings.clientSpeedDownAlt(minutes, downNow, downHighest),
            strings.clientSpeedUpAlt(minutes, upNow, upHighest),
          ],
        ].join('\n'),
        columns: [
          strings.clientSpeedColLine,
          if (window.unreadable)
            strings.clientSpeedLastReading
          else
            strings.clientSpeedColNow,
          strings.clientSpeedColHighest,
        ],
        rows: [
          [strings.clientBoardDownSpeedLabel, downNow, downHighest],
          [strings.clientBoardUpSpeedLabel, upNow, upHighest],
        ],
        chart: Column(
          key: const ValueKey('client-speed-chart'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings.clientSpeedScale(formatSpeed(context, window.peak)),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 120,
              child: CustomPaint(
                painter: SpeedPainter(
                  samples: window.samples,
                  peak: math.max(window.peak, 1),
                  down: colors.downloading.accent,
                  up: colors.downloaded.accent,
                  axis: theme.colorScheme.outline,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: Text(
                    strings.clientSpeedAgo(minutes),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    window.unreadable
                        ? strings.clientSpeedLastReading
                        : strings.clientSpeedNow,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                _Legend(
                  key: const ValueKey('client-speed-legend-down'),
                  icon: Icons.arrow_downward,
                  color: colors.downloading.accent,
                  text: strings.clientSpeedDownLine,
                ),
                _Legend(
                  key: const ValueKey('client-speed-legend-up'),
                  icon: Icons.arrow_upward,
                  color: colors.downloaded.accent,
                  text: strings.clientSpeedUpLine,
                ),
              ],
            ),
            if (window.unreadable) HomeNote(strings.clientSpeedGap),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.icon,
    required this.color,
    required this.text,
    super.key,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            icon,
            size: MediaQuery.textScalerOf(context).scale(18),
            color: color,
          ),
        ),
        const SizedBox(width: 4),
        Flexible(child: Text(text)),
      ],
    ),
  );
}

class SpeedPainter extends CustomPainter {
  const SpeedPainter({
    required this.samples,
    required this.peak,
    required this.down,
    required this.up,
    required this.axis,
  });

  final List<SpeedSample> samples;
  final int peak;
  final Color down;
  final Color up;
  final Color axis;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 4.0;
    final width = size.width - 2 * inset;
    final height = size.height - 2 * inset;
    canvas.drawLine(
      Offset(0, size.height - inset),
      Offset(size.width, size.height - inset),
      Paint()
        ..color = axis
        ..strokeWidth = 1,
    );
    final first = samples.first.at;
    final span = math.max(samples.last.at.difference(first).inMilliseconds, 1);
    Offset point(SpeedSample sample, int value) => Offset(
      inset + width * sample.at.difference(first).inMilliseconds / span,
      inset + height * (1 - value / peak),
    );
    void line(
      int Function(SpeedSample) pick,
      Color color, {
      bool dashed = false,
    }) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      var run = <Offset>[];
      void flush() {
        if (run.length == 1) {
          canvas.drawCircle(run.first, 3, Paint()..color = color);
        } else if (run.length > 1) {
          final path = Path()..moveTo(run.first.dx, run.first.dy);
          for (final next in run.skip(1)) {
            path.lineTo(next.dx, next.dy);
          }
          canvas.drawPath(dashed ? _dashes(path) : path, paint);
        }
        run = [];
      }

      for (final sample in samples) {
        if (sample.isGap) {
          flush();
        } else {
          run.add(point(sample, pick(sample)));
        }
      }
      flush();
    }

    line((sample) => sample.down!, down);
    line((sample) => sample.up!, up, dashed: true);
  }

  Path _dashes(Path path) {
    final out = Path();
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 14) {
        out.addPath(
          metric.extractPath(at, math.min(at + 8, metric.length)),
          Offset.zero,
        );
      }
    }
    return out;
  }

  @override
  bool shouldRepaint(SpeedPainter old) =>
      !identical(old.samples, samples) ||
      old.peak != peak ||
      old.down != down ||
      old.up != up ||
      old.axis != axis;
}
