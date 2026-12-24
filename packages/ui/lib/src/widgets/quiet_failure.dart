import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import '../theme/cinema_colors.dart';
import 'failure_message.dart';

class QuietReadFailure extends StatelessWidget {
  const QuietReadFailure({
    required this.failure,
    required this.onRetry,
    this.heading,
    this.retryLabel,
    super.key,
  });

  final ServiceFailure failure;

  final VoidCallback onRetry;

  final String? heading;

  final String? retryLabel;

  static const retryTarget = 48.0;

  static IconData iconOf(ServiceFailure failure) => switch (failure) {
    Unreachable() || DnsFailure() => Icons.cloud_off,
    AuthFailed() => Icons.lock_outline,
    Forbidden() => Icons.block,
    _ => Icons.info_outline,
  };

  @override
  Widget build(BuildContext context) {
    final muted = CinemaColors.of(context).textMuted;
    final style = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: muted);
    final iconSize = MediaQuery.textScalerOf(context).scale(16);
    final text = [?heading, failureMessage(context, failure)].join('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: ExcludeSemantics(
                child: Icon(iconOf(failure), size: iconSize, color: muted),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(text, style: style),
              ),
            ),
          ],
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(retryTarget, retryTarget),
              foregroundColor: muted,
            ),
            onPressed: onRetry,
            child: Text(retryLabel ?? UiLocalizations.of(context).retry),
          ),
        ),
      ],
    );
  }
}
