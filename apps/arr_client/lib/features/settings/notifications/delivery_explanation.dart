library;

import 'package:material_ui/material_ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';

class DeliveryExplanation extends StatelessWidget {
  const DeliveryExplanation({
    required this.profileName,
    required this.padding,
    super.key,
  });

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
