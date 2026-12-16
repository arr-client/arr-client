import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import 'prowlarr_source.dart';

const figuresDays = 30;

const slowResponseMs = 2000;

typedef IndexerFigures = Map<int, IndexerStat>;

final indexerFiguresProvider = FutureProvider.autoDispose
    .family<Result<IndexerFigures, ServiceFailure>?, ProwlarrSource>((
      ref,
      source,
    ) async {
      final provider = source.provider;
      if (provider is! IndexerStatistics) return null;
      final to = DateTime.now();
      final from = to.subtract(const Duration(days: figuresDays));
      final answer = await source.guard(
        () => provider.indexerStatistics(from: from, to: to),
      );
      return switch (answer) {
        Ok(:final value) => Ok({
          for (final stat in value)
            if (stat.queries + stat.grabs > 0) stat.id: stat,
        }),
        Err(:final error) => Err(error),
      };
    });

String responseText(ProwlarrLocalizations strings, int ms) {
  if (ms < 1000) return strings.indexerMilliseconds(ms);
  final tenths = (ms / 100).round();
  final text = tenths % 10 == 0 ? '${tenths ~/ 10}' : '${tenths / 10}';
  return strings.indexerSeconds(text);
}

bool isSlow(IndexerStat stat) =>
    stat.queries > 0 && stat.averageResponseMs >= slowResponseMs;

typedef FigureLine = ({IconData icon, String text, bool warning});

List<FigureLine> figureLines(ProwlarrLocalizations strings, IndexerStat stat) =>
    [
      (
        icon: Icons.search,
        text: strings.indexerFigureQueries(stat.queries),
        warning: false,
      ),
      (
        icon: Icons.download_outlined,
        text: strings.indexerFigureGrabs(stat.grabs),
        warning: false,
      ),
      (
        icon: stat.failures > 0 ? Icons.warning_amber : Icons.error_outline,
        text: strings.indexerFigureFailed(stat.failures),
        warning: stat.failures > 0,
      ),
      if (stat.queries > 0)
        (
          icon: isSlow(stat) ? Icons.warning_amber : Icons.timer_outlined,
          text: strings.indexerFigureResponse(
            isSlow(stat) ? 'slow' : 'normal',
            responseText(strings, stat.averageResponseMs),
          ),
          warning: isSlow(stat),
        ),
    ];

class IndexerFiguresView extends StatelessWidget {
  const IndexerFiguresView({required this.stat, required this.tone, super.key});

  final IndexerStat? stat;

  final StateTone tone;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final theme = Theme.of(context);
    final warning = ItemStateColors.ofContext(context).needsAttention;
    final onTone = theme.textTheme.bodyMedium?.copyWith(
      color: tone.onContainer,
    );
    final size = MediaQuery.textScalerOf(context).scale(16);
    final period = Text(
      strings.indexerFiguresPeriod(figuresDays),
      style: onTone?.copyWith(fontWeight: FontWeight.bold),
    );
    final found = stat;
    if (found == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          period,
          Text(strings.indexerFiguresNone, style: onTone),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        period,
        const SizedBox(height: 4),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final line in figureLines(strings, found))
              line.warning
                  ? DecoratedBox(
                      decoration: BoxDecoration(
                        color: warning.container,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: warning.accent),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(line.icon, size: size, color: warning.accent),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                line.text,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: warning.onContainer,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(line.icon, size: size, color: tone.accent),
                        const SizedBox(width: 4),
                        Flexible(child: Text(line.text, style: onTone)),
                      ],
                    ),
          ],
        ),
      ],
    );
  }
}

class FiguresUnread extends StatelessWidget {
  const FiguresUnread({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final tone = ItemStateColors.ofContext(context).needsAttention;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.warning_amber,
                size: MediaQuery.textScalerOf(context).scale(16),
                color: tone.accent,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(strings.indexerFiguresUnread)),
            ],
          ),
        ),
        TextButton(
          onPressed: onRetry,
          child: Text(strings.indexerFiguresRetry),
        ),
      ],
    );
  }
}
