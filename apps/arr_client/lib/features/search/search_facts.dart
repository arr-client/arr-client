import 'package:core/core.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../library/library_details.dart' show runtimeText;

List<String> factDetails(CandidateFacts facts, int? year) => [
  if (year case final year?) '$year',
  ?facts.network,
  ?facts.studio,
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
      ?facts.series,
      ?facts.typeLabel,
      ?facts.disambiguation,
      if (facts.runtimeMinutes case final minutes?)
        runtimeText(strings, Duration(minutes: minutes)),
      ?facts.certification,
      if (facts.seasonCount case final count?) strings.searchSeasons(count),
      if (facts.trackCount case final count?) strings.searchTracks(count),
      if (facts.pageCount case final count?) strings.searchPages(count),
      ...facts.genres,
    ];
    final colors = ItemStateColors.ofContext(context);
    final movie = switch (facts.movieStatus) {
      MovieStatus.tba => (
        Icons.hourglass_empty,
        strings.searchMovieTba,
        colors.unreleased,
      ),
      MovieStatus.announced => (
        Icons.campaign_outlined,
        strings.searchMovieAnnounced,
        colors.unreleased,
      ),
      MovieStatus.inCinemas => (
        Icons.theaters_outlined,
        strings.searchMovieInCinemas,
        colors.onAir,
      ),
      MovieStatus.released => (
        Icons.event_available_outlined,
        strings.searchMovieReleased,
        colors.unmonitored,
      ),
      MovieStatus.deleted || MovieStatus.unknown => null,
    };
    final (statusIcon, statusText) = switch (facts.status) {
      SeriesStatus.ended => (Icons.stop_circle_outlined, strings.searchEnded),
      SeriesStatus.upcoming => (Icons.schedule, strings.searchUpcoming),
      SeriesStatus.continuing when facts.showsContinuing => (
        Icons.play_circle_outline,
        strings.searchContinuing,
      ),
      _ => (null, null),
    };
    final rating = facts.rating;
    final ratingText = rating == null
        ? null
        : _ratingText(context, strings, rating, facts);
    final spoken = [
      if (about.isNotEmpty) about.join(', '),
      ?movie?.$2,
      ?statusText,
      ?ratingText,
    ].join('. ');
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
    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (about.isNotEmpty) Text(about.join(', '), style: quiet),
          if (statusText != null || ratingText != null || movie != null)
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                if (movie != null)
                  StateChip(tone: movie.$3, icon: movie.$1, text: movie.$2),
                if (statusIcon != null && statusText != null)
                  mark(
                    statusIcon,
                    statusText,
                    facts.status == SeriesStatus.upcoming
                        ? theme.colorScheme.tertiary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                if (ratingText != null)
                  mark(
                    Icons.star_outline,
                    ratingText,
                    theme.colorScheme.onSurfaceVariant,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

String _ratingText(
  BuildContext context,
  AppLocalizations strings,
  double rating,
  CandidateFacts facts,
) {
  final value = NumberFormat.decimalPatternDigits(
    locale: Localizations.localeOf(context).toString(),
    decimalDigits: rating > 10 ? 0 : 1,
  ).format(rating);
  if (facts.ratingSource case final source?) {
    return strings.searchRatingFrom(source, value);
  }
  if (facts.ratingScale case final scale?) {
    return strings.searchRatingOf(value, scale);
  }
  return strings.searchRating(value);
}
