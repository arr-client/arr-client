import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'queue_labels.dart';

class QueueGlance extends StatelessWidget {
  const QueueGlance({required this.item, super.key});

  final QueueItem item;

  @override
  Widget build(BuildContext context) {
    final (icon, _) = queueSeverityIcon(
      Theme.of(context).colorScheme,
      queueGlanceSeverity(item),
    );
    final color = queueItemState(item).tone(context).accent;
    final code = queueEpisodeCode(context, item);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (code != null) Text(code),
        if (!isWaitingRelease(item)) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(value: item.progress),
        ],
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(queueGlanceLine(context, item))),
          ],
        ),
      ],
    );
  }
}
