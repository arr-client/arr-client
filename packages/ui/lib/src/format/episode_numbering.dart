/// How an episode is named by its place in its series.
library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import 'date_format.dart';

/// [code], where [episode] stands by season and episode, with what its series
/// names it by: for a series of type anime its absolute number after the code,
/// for a daily series the day it aired before it. Any other episode is [code].
///
/// [context] must be below the app's localizations.
String episodeNumbering(BuildContext context, Episode episode, String code) {
  final strings = UiLocalizations.of(context);
  return switch (episode) {
    Episode(
      seriesType: SeriesType.anime,
      absoluteEpisodeNumber: final number?,
    ) =>
      strings.episodeWithAbsolute(code, number),
    Episode(seriesType: SeriesType.daily, airDay: final day?) =>
      strings.episodeWithDate(formatCalendarDay(context, day), code),
    _ => code,
  };
}

/// What a release parsed to, for a line of its row; null where it parsed to no
/// absolute numbers.
///
/// [context] must be below the app's localizations.
String? releaseNumberingText(BuildContext context, Release release) {
  final numbering = release.numbering;
  if (numbering == null) return null;
  final strings = UiLocalizations.of(context);
  final parts = [
    if (numbering.seasonNumber case final season?)
      strings.releaseNumberSeason(season),
    if (numbering.fullSeason)
      strings.releaseNumberFullSeason
    else if (numbering.episodeNumbers.isNotEmpty)
      strings.releaseNumberEpisodes(
        numbering.episodeNumbers.length,
        numberRanges(numbering.episodeNumbers),
      ),
    strings.releaseNumberAbsolute(
      numberRanges(numbering.absoluteEpisodeNumbers),
    ),
  ];
  return strings.releaseNumbering(parts.join(', '));
}

/// [numbers] with runs written as ranges: `101-104, 107`.
String numberRanges(List<int> numbers) {
  final sorted = {...numbers}.toList()..sort();
  final parts = <String>[];
  var index = 0;
  while (index < sorted.length) {
    var end = index;
    while (end + 1 < sorted.length && sorted[end + 1] == sorted[end] + 1) {
      end++;
    }
    parts.add(
      end == index
          ? '${sorted[index]}'
          : end == index + 1
          ? '${sorted[index]}, ${sorted[end]}'
          : '${sorted[index]}-${sorted[end]}',
    );
    index = end + 1;
  }
  return parts.join(', ');
}
