import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import '../models/history_stats.dart';

class DownloadsChart extends StatelessWidget {
  const DownloadsChart({required this.counts, super.key});

  final DownloadCounts counts;

  static const height = 96.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ChartPalette.ofContext(context);
    final days = counts.days;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: SizedBox(
            height: height,
            child: CustomPaint(
              key: const ValueKey('downloads-chart'),
              painter: DownloadsPainter(
                days: days,
                movies: palette.at(0),
                episodes: palette.at(1),
                ink: theme.colorScheme.onSurfaceVariant,
                baseline: theme.colorScheme.outlineVariant,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: Text(days.first.date, style: theme.textTheme.labelSmall),
              ),
              if (days.length > 1) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    days.last.date,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.labelSmall,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class DownloadsLegend extends StatelessWidget {
  const DownloadsLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = ChartPalette.ofContext(context);
    Widget item(Color color, bool striped, IconData icon, String label) =>
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: 16,
                child: CustomPaint(
                  painter: SwatchPainter(color: color, striped: striped),
                ),
              ),
              const SizedBox(width: 6),
              Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Flexible(child: Text(label, style: theme.textTheme.bodySmall)),
            ],
          ),
        );
    return Wrap(
      spacing: 16,
      runSpacing: 4,
      children: [
        item(
          palette.at(0),
          false,
          Icons.movie_outlined,
          strings.historyStatsLegendMovies,
        ),
        item(
          palette.at(1),
          true,
          Icons.tv_outlined,
          strings.historyStatsLegendEpisodes,
        ),
      ],
    );
  }
}

class DownloadsTable extends StatelessWidget {
  const DownloadsTable({required this.days, super.key});

  final List<DownloadDay> days;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    String cell(int? count) => count?.toString() ?? strings.historyStatsNoCount;
    Widget line(
      String date,
      String movies,
      String episodes,
      TextStyle? style, {
      required String label,
    }) => Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 4, child: Text(date, style: style)),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: Text(movies, textAlign: TextAlign.end, style: style),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: Text(episodes, textAlign: TextAlign.end, style: style),
            ),
          ],
        ),
      ),
    );
    final header = theme.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w700,
    );
    return Column(
      key: const ValueKey('downloads-table'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line(
          strings.historyStatsDate,
          strings.movies,
          strings.episodes,
          header,
          label:
              '${strings.historyStatsDate}, ${strings.movies}, ${strings.episodes}',
        ),
        const Divider(height: 1),
        for (final day in days)
          line(
            day.date,
            cell(day.movies),
            cell(day.episodes),
            theme.textTheme.bodyMedium,
            label: strings.historyStatsRowLabel(
              day.date,
              cell(day.movies),
              cell(day.episodes),
            ),
          ),
      ],
    );
  }
}

class DownloadsPainter extends CustomPainter {
  const DownloadsPainter({
    required this.days,
    required this.movies,
    required this.episodes,
    required this.ink,
    required this.baseline,
  });

  final List<DownloadDay> days;
  final Color movies;
  final Color episodes;
  final Color ink;
  final Color baseline;

  static const _tick = 2.0;
  static const _dot = 2.5;

  @override
  void paint(Canvas canvas, Size size) {
    if (days.isEmpty) return;
    final most = days.fold(0, (m, day) => day.total > m ? day.total : m);
    final slot = size.width / days.length;
    final barWidth = (slot * 0.7).clamp(2.0, 24.0);
    final room = size.height - 2 * _dot - 6;
    final floor = size.height - 1;
    canvas.drawLine(
      Offset(0, floor),
      Offset(size.width, floor),
      Paint()
        ..color = baseline
        ..strokeWidth = 1,
    );
    for (final (index, day) in days.indexed) {
      final left = slot * index + (slot - barWidth) / 2;
      final moviesHeight = (day.movies ?? 0) / (most == 0 ? 1 : most) * room;
      final episodesHeight =
          (day.episodes ?? 0) / (most == 0 ? 1 : most) * room;
      final moviesTop = floor - moviesHeight;
      final episodesTop = moviesTop - episodesHeight;
      if (moviesHeight > 0) {
        canvas.drawRect(
          Rect.fromLTRB(left, moviesTop, left + barWidth, floor),
          Paint()..color = movies,
        );
      }
      if (episodesHeight > 0) {
        _striped(
          canvas,
          Rect.fromLTRB(left, episodesTop, left + barWidth, moviesTop),
        );
      }
      final known = day.movies != null && day.episodes != null;
      if (known && day.total == 0) {
        canvas.drawRect(
          Rect.fromLTRB(left, floor - _tick, left + barWidth, floor),
          Paint()..color = ink,
        );
      } else if (!known) {
        canvas.drawCircle(
          Offset(left + barWidth / 2, episodesTop - _dot - 3),
          _dot,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }
  }

  void _striped(Canvas canvas, Rect rect) {
    final line = Paint()
      ..color = episodes
      ..strokeWidth = 1.5;
    canvas.save();
    canvas.clipRect(rect);
    for (var x = rect.left - rect.height; x < rect.right; x += 4) {
      canvas.drawLine(
        Offset(x, rect.bottom),
        Offset(x + rect.height, rect.top),
        line,
      );
    }
    canvas.restore();
    canvas.drawRect(
      rect.deflate(0.75),
      Paint()
        ..color = episodes
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(DownloadsPainter old) =>
      old.days != days ||
      old.movies != movies ||
      old.episodes != episodes ||
      old.ink != ink ||
      old.baseline != baseline;
}

class SwatchPainter extends CustomPainter {
  const SwatchPainter({required this.color, required this.striped});

  final Color color;
  final bool striped;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (!striped) {
      canvas.drawRect(rect, Paint()..color = color);
      return;
    }
    final line = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    canvas.save();
    canvas.clipRect(rect);
    for (var x = -size.height; x < size.width; x += 4) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), line);
    }
    canvas.restore();
    canvas.drawRect(
      rect.deflate(0.75),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(SwatchPainter old) =>
      old.color != color || old.striped != striped;
}
