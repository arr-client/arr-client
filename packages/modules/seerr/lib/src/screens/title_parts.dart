library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/seerr_localizations.dart';
import 'labels.dart';

class TitlePoster extends StatelessWidget {
  const TitlePoster({
    required this.title,
    required this.artwork,
    required this.width,
    this.initials = false,
    super.key,
  });

  final DiscoveryTitle title;

  final ArtworkLoader artwork;

  final double width;

  final bool initials;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: width * 1.5,
    child: ArtworkPoster(
      kind: mediaKindOf(title.mediaType),
      images: [?title.poster],
      artwork: artwork,
      width: width,
      title: initials ? title.title : null,
      initials: initials,
    ),
  );
}

String titleFacts(SeerrLocalizations strings, DiscoveryTitle title) => [
  mediaTypeLabel(strings, title.mediaType),
  if (title.year case final year?) '$year',
].join(' · ');

TextSpan titleFactsSpan(
  BuildContext context,
  SeerrLocalizations strings,
  DiscoveryTitle title,
) {
  final rating = title.rating;
  const star = Icons.star;
  return TextSpan(
    text: titleFacts(strings, title),
    children: [
      if (rating != null) ...[
        const TextSpan(text: ' · '),
        TextSpan(
          text: String.fromCharCode(star.codePoint),
          semanticsLabel: '',
          style: TextStyle(
            fontFamily: star.fontFamily,
            package: star.fontPackage,
          ),
        ),
        const TextSpan(text: ' '),
        TextSpan(
          text: UiLocalizations.of(context).posterCardRating(rating),
          semanticsLabel: strings.titleRating(rating),
        ),
      ],
    ],
  );
}

String? releaseLine(
  BuildContext context,
  SeerrLocalizations strings,
  DateTime? date, {
  required DateTime now,
  required bool upcoming,
}) {
  if (date == null) return null;
  final day = formatYearMonthDay(context, date);
  if (!upcoming || !showRelativeDates(context)) return day;
  final days = DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  if (days < 0) return day;
  final when = switch (days) {
    0 => strings.releaseToday,
    1 => strings.releaseTomorrow,
    < 90 => strings.releaseInDays(days),
    < 730 => strings.releaseInMonths(days ~/ 30),
    _ => strings.releaseInYears(days ~/ 365),
  };
  return strings.releaseDateWhen(day, when);
}

String? genreLine(DiscoveryTitle title, Map<int, String>? names) {
  if (names == null) return null;
  final named = [for (final id in title.genreIds) ?names[id]].take(2);
  return named.isEmpty ? null : named.join(', ');
}

class IconLine extends StatelessWidget {
  const IconLine(this.icon, this.text, {super.key});

  final IconData icon;

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: MediaQuery.textScalerOf(context).scale(16),
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
