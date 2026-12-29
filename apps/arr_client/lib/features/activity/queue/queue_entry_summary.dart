import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'client_progress_lines.dart';
import 'queue_labels.dart';

class QueueEntrySummary extends StatelessWidget {
  const QueueEntrySummary({
    required this.item,
    this.instanceName,
    this.clientProgress,
    this.withReasons = false,
    super.key,
  });

  final bool withReasons;

  final QueueItem item;

  final String? instanceName;

  final ClientProgressLines? clientProgress;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final (icon, _) = queueSeverityIcon(
      theme.colorScheme,
      queueShownSeverity(item),
    );
    final color = queueItemState(item).tone(context).accent;
    final waiting = isWaitingRelease(item);
    final percent = queuePercent(context, item.progress);
    final amounts = [
      if (!waiting) percent,
      if (!waiting && item.sizeLeft > 0)
        strings.queueSizeLeft(formatBytes(context, item.sizeLeft)),
      ?queueTimeLabel(context, item),
    ];
    final source = [?item.quality?.name, ?item.downloadClient, ?instanceName];
    final numbering = switch (item.episode) {
      final episode? => queueEpisodeNumbering(
        context,
        episode,
        strings.wantedEpisodeNumber(
          '${episode.seasonNumber}'.padLeft(2, '0'),
          '${episode.episodeNumber}'.padLeft(2, '0'),
        ),
      ),
      null => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (queueIsNamed(item)) Text(queueTitle(strings, item)),
        if (numbering != null) Text(numbering),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                withReasons
                    ? queueHeadline(strings, item)
                    : queueNeedsLook(item)
                    ? queueAttentionLine(strings, item)
                    : queueCalmState(strings, item),
              ),
            ),
          ],
        ),
        if (withReasons && queueShownSeverity(item) != QueueSeverity.ok)
          if (item.messages.firstOrNull case final message?)
            Text(message, maxLines: 2, overflow: TextOverflow.ellipsis),
        if (!waiting) ...[
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: LinearProgressIndicator(value: item.progress),
          ),
          const SizedBox(height: 8),
        ],
        if (amounts.isNotEmpty) Text(amounts.join(' · ')),
        if (clientProgress case final lines?) ...[
          const SizedBox(height: 4),
          lines,
          const SizedBox(height: 4),
        ],
        if (source.isNotEmpty) Text(source.join(' · ')),
        if (queueColumnsLine(context, item) case final columns?) Text(columns),
        if (queueTimingLine(context, item, DateTime.now()) case final timing?)
          Text(timing),
      ],
    );
  }
}
