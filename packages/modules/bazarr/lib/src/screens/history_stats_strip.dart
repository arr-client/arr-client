import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import '../models/history_stats.dart';
import 'bazarr_source.dart';
import 'read_controllers.dart';

class HistoryStatsStrip extends ConsumerWidget {
  const HistoryStatsStrip({required this.source, super.key});

  final BazarrSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(historyStatsProvider(source));
    final controller = ref.read(historyStatsProvider(source).notifier);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: switch (state) {
        ViewLoading() => const _Reading(),
        ViewError(:final failure) => _Failed(
          reason: failureMessage(context, failure),
          onRetry: () => unawaited(controller.reload()),
        ),
        ViewData(:final value) => _Figures(stats: value),
      },
    );
  }
}

class _Reading extends StatelessWidget {
  const _Reading();

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    return Semantics(
      liveRegion: true,
      container: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 112),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
              Flexible(child: Text(strings.historyStatsReading)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.reason, required this.onRetry});

  final String reason;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    return Row(
      children: [
        Expanded(child: Text(strings.historyStatsFailed(reason))),
        IconButton(
          tooltip: strings.refresh,
          icon: const Icon(Icons.refresh),
          onPressed: onRetry,
        ),
      ],
    );
  }
}

class _Figures extends StatelessWidget {
  const _Figures({required this.stats});

  final HistoryStats stats;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            strings.historyStatsHeading,
            style: theme.textTheme.titleSmall,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Period(name: strings.historyStatsWeek, counts: stats.week),
            _Period(name: strings.historyStatsMonth, counts: stats.month),
          ],
        ),
        const SizedBox(height: 4),
        Text(strings.historyStatsNote, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _Period extends StatelessWidget {
  const _Period({required this.name, required this.counts});

  final String name;

  final DownloadCounts counts;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final text = strings.historyStatsCounts(counts.movies, counts.episodes);
    return Semantics(
      container: true,
      label: strings.historyStatsLabel(name, text),
      child: ExcludeSemantics(
        child: Material(
          color: theme.colorScheme.surfaceContainerHighest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.download_done_outlined),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: theme.textTheme.labelLarge),
                      Text(text),
                    ],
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
