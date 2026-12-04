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
String episodeNumbering(BuildContext context, Episode episode, String code) =>
    numberingOf(
      context,
      code,
      seriesType: episode.seriesType,
      absolute: episode.absoluteEpisodeNumber,
      airDay: episode.airDay,
    );

/// [code] with what the series names its episodes by, for an episode that is
/// not an [Episode], such as that of a queue entry. Null where that adds
/// nothing, which is for any series but an anime with an absolute number or a
/// daily one with a day.
///
/// [context] must be below the app's localizations.
String? queueEpisodeNumbering(
  BuildContext context,
  QueueEpisode episode,
  String code,
) {
  final text = numberingOf(
    context,
    code,
    seriesType: episode.seriesType,
    absolute: episode.absoluteEpisodeNumber,
    airDay: episode.airDay,
  );
  return text == code ? null : text;
}

/// The one rule of both, for what it is given.
String numberingOf(
  BuildContext context,
  String code, {
  required SeriesType seriesType,
  required int? absolute,
  required DateTime? airDay,
}) {
  final strings = UiLocalizations.of(context);
  return switch ((seriesType, absolute, airDay)) {
    (SeriesType.anime, final number?, _) => strings.episodeWithAbsolute(
      code,
      number,
    ),
    (SeriesType.daily, _, final day?) => strings.episodeWithDate(
      formatCalendarDay(context, day),
      code,
    ),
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
  final absolute = numbering.absoluteEpisodeNumbers;
  if (numbering.seasonNumber == null &&
      !numbering.fullSeason &&
      numbering.episodeNumbers.isEmpty) {
    return strings.releaseNumberAbsoluteOnly(
      {...absolute}.length,
      numberRanges(absolute),
    );
  }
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
