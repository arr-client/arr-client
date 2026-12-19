import 'package:material_ui/material_ui.dart';

import '../format/date_format.dart';
import '../l10n/generated/ui_localizations.dart';
import 'view_state.dart';

String lastSearchedLabel(
  BuildContext context,
  UiLocalizations strings,
  DateTime? searched,
  DateTime now,
) {
  if (searched == null) return strings.lastSearchedNever;
  if (!showRelativeDates(context)) {
    return strings.lastSearchedOn(formatSpokenWhen(context, searched));
  }
  final ago = now.difference(searched);
  if (ago.inMinutes < 1) return strings.lastSearchedNow;
  if (ago.inHours < 1) return strings.lastSearchedMinutes(ago.inMinutes);
  if (ago.inDays < 1) return strings.lastSearchedHours(ago.inHours);
  return strings.lastSearchedDays(ago.inDays);
}

String lastSearchedAsRead(UiLocalizations strings, String line, Duration age) {
  if (age.inDays > 0) return strings.lastSearchedAsReadDays(line, age.inDays);
  if (age.inHours > 0) {
    return strings.lastSearchedAsReadHours(line, age.inHours);
  }
  if (age.inMinutes > 0) {
    return strings.lastSearchedAsReadMinutes(line, age.inMinutes);
  }
  return strings.lastSearchedAsReadNow(line);
}

class LastSearchedLine extends StatelessWidget {
  const LastSearchedLine({
    required this.searched,
    required this.reported,
    this.staleness,
    this.now,
    super.key,
  });

  final DateTime? searched;

  final bool reported;

  final Staleness? staleness;

  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final searched = this.searched;
    if (searched == null && !reported) return const SizedBox.shrink();
    final strings = UiLocalizations.of(context);
    final theme = Theme.of(context);
    final moment = now ?? DateTime.now();
    final label = lastSearchedLabel(context, strings, searched, moment);
    final read = staleness;
    final text = read == null
        ? label
        : lastSearchedAsRead(strings, label, moment.difference(read.fetchedAt));
    final color = theme.colorScheme.onSurfaceVariant;
    final line = ConstrainedBox(
      constraints: BoxConstraints(minHeight: searched == null ? 0 : 48),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            searched == null ? Icons.search_off : Icons.search,
            size: MediaQuery.textScalerOf(context).scale(16),
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: searched == null
          ? Semantics(container: true, child: line)
          : Tooltip(
              message: formatSpokenWhen(context, searched),
              triggerMode: TooltipTriggerMode.tap,
              child: line,
            ),
    );
  }
}
