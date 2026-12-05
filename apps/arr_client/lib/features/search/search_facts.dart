import 'package:core/core.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';

List<String> factDetails(CandidateFacts facts, int? year) => [
  if (year case final year?) '$year',
  ?facts.network,
];

class FactLines extends StatelessWidget {
  const FactLines({required this.facts, super.key});

  final CandidateFacts facts;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final about = [
      if (facts.seasonCount case final count?) strings.searchSeasons(count),
      ...facts.genres,
    ];
    final (statusIcon, statusText) = switch (facts.status) {
      SeriesStatus.ended => (Icons.stop_circle_outlined, strings.searchEnded),
      SeriesStatus.upcoming => (Icons.schedule, strings.searchUpcoming),
      _ => (null, null),
    };
    final rating = facts.rating;
    Widget mark(IconData icon, String text, Color? color) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: scaler.scale(16), color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: theme.textTheme.labelLarge?.copyWith(color: color),
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (about.isNotEmpty) Text(about.join(', '), style: quiet),
        if (statusText != null || rating != null)
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              if (statusIcon != null && statusText != null)
                mark(
                  statusIcon,
                  statusText,
                  facts.status == SeriesStatus.upcoming
                      ? theme.colorScheme.tertiary
                      : theme.colorScheme.onSurfaceVariant,
                ),
              if (rating != null)
                mark(
                  Icons.star_outline,
                  strings.searchRating(
                    NumberFormat.decimalPatternDigits(
                      locale: Localizations.localeOf(context).toString(),
                      decimalDigits: 1,
                    ).format(rating),
                  ),
                  theme.colorScheme.onSurfaceVariant,
                ),
            ],
          ),
      ],
    );
  }
}
