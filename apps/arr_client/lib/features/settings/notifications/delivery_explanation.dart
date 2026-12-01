/// What the user can expect of notifications (spec story 12, scenarios 1, 3 and
/// 5).
library;

import 'package:material_ui/material_ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';

/// Explains when notifications arrive, and about what.
class DeliveryExplanation extends StatelessWidget {
  const DeliveryExplanation({
    required this.profileName,
    required this.padding,
    super.key,
  });

  /// The active profile's, the only one checked.
  final String profileName;

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: padding.add(const EdgeInsets.symmetric(vertical: 8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Semantics(
            header: true,
            child: Text(
              strings.deliveryTitle,
              style: theme.textTheme.titleSmall,
            ),
          ),
          for (final paragraph in [
            strings.deliveryPeriodic,
            strings.deliveryDelayed,
            strings.deliveryMissed,
            strings.deliveryProfile(profileName),
          ])
            Text(
              paragraph,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}
