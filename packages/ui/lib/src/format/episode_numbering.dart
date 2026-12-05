library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import 'date_format.dart';

String episodeNumbering(BuildContext context, Episode episode, String code) =>
    numberingOf(
      context,
      code,
      seriesType: episode.seriesType,
      absolute: episode.absoluteEpisodeNumber,
      airDay: episode.airDay,
    );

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
