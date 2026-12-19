import 'package:material_ui/material_ui.dart';

import '../format/date_format.dart';
import '../l10n/generated/ui_localizations.dart';
import '../theme/cinema_colors.dart';
import '../theme/cinema_text.dart';

class ReadStamp extends StatelessWidget {
  const ReadStamp({required this.readAt, this.now, super.key});

  final DateTime readAt;

  final DateTime? now;

  static const dotSize = 6.0;

  String _when(BuildContext context) {
    final local = readAt.toLocal();
    final today = (now ?? DateTime.now()).toLocal();
    final sameDay =
        local.year == today.year &&
        local.month == today.month &&
        local.day == today.day;
    return sameDay
        ? formatTime(context, readAt)
        : formatDayAndTime(context, readAt);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UiLocalizations.of(context);
    final when = _when(context);
    return Semantics(
      container: true,
      label: l10n.readStampSpoken(when),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: dotSize,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: CinemaColors.of(context).textDim,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                l10n.readStampSeen(when),
                style: CinemaText.stamp(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
