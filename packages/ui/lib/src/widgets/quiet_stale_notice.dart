import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import '../theme/cinema_colors.dart';
import 'auto_retry.dart';
import 'quiet_failure.dart';
import 'read_stamp.dart';
import 'screen_margin.dart';
import 'view_state.dart';

class QuietStaleNotice extends StatelessWidget {
  const QuietStaleNotice({
    required this.staleness,
    required this.onRetry,
    this.source,
    this.actionsOff = false,
    this.padded = false,
    this.rereadBar = true,
    this.headingOf,
    this.now,
    super.key,
  });

  final Staleness staleness;

  final VoidCallback onRetry;

  final String? source;

  final bool actionsOff;

  final bool padded;

  final bool rereadBar;

  final String Function(BuildContext context, ServiceFailure failure)?
  headingOf;

  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final l10n = UiLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = CinemaColors.of(context);
    final failure = staleness.failure;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            if (source case final source?)
              Text(
                source,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.text,
                ),
              ),
            ReadStamp(readAt: staleness.fetchedAt, now: now),
          ],
        ),
        if (actionsOff) ...[
          const SizedBox(height: 4),
          Text(
            l10n.quietStaleActionsOff,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.textMuted),
          ),
        ],
        if (failure != null)
          QuietReadFailure(
            failure: failure,
            onRetry: onRetry,
            heading: headingOf?.call(context, failure),
          )
        else if (rereadBar) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(semanticsLabel: l10n.loading),
        ],
      ],
    );
    final notice = padded
        ? LayoutBuilder(
            builder: (context, constraints) => Padding(
              padding: EdgeInsets.symmetric(
                horizontal: screenMargin(constraints.maxWidth),
                vertical: 8,
              ),
              child: body,
            ),
          )
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: body,
          );
    return failure == null
        ? notice
        : AutoRetry(failure: failure, onRetry: onRetry, child: notice);
  }
}
