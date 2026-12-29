library;

import 'package:core/core.dart';

import 'poster_image.dart';

bool _regular(SubtitleLanguage language) => !language.forced && !language.hi;

List<SubtitleLanguage> _regularOf(SubtitleWant want) => [
  for (final language in want.missing)
    if (_regular(language)) language,
];

List<SubtitleLanguage> _union(Iterable<List<SubtitleLanguage>> lists) {
  final seen = <String>{};
  return [
    for (final list in lists)
      for (final language in list)
        if (seen.add(language.code)) language,
  ];
}

List<SubtitleWaiting> waitingMovies(List<SubtitleWant> wants) => [
  for (final want in wants)
    if (_regularOf(want) case final missing when missing.isNotEmpty)
      SubtitleWaiting(
        media: want.media,
        title: want.title,
        count: 1,
        languages: missing,
        poster: wantedPoster(want.media),
      ),
];

List<SubtitleWaiting> waitingSeries(
  List<SubtitleWant> wants, {
  required bool partial,
}) {
  final order = <int>[];
  final groups = <int, List<SubtitleWant>>{};
  for (final want in wants) {
    final seriesId = want.media.seriesId;
    if (seriesId == null || _regularOf(want).isEmpty) continue;
    final group = groups.putIfAbsent(seriesId, () {
      order.add(seriesId);
      return [];
    });
    group.add(want);
  }
  return [
    for (final seriesId in order)
      SubtitleWaiting(
        media: SubtitleMedia.series(seriesId),
        title:
            groups[seriesId]!.first.seriesTitle ??
            groups[seriesId]!.first.title,
        count: groups[seriesId]!.length,
        atLeast: partial,
        languages: _union(groups[seriesId]!.map(_regularOf)),
        poster: wantedPoster(SubtitleMedia.series(seriesId)),
      ),
  ];
}

List<SubtitleWaiting> interleaved(
  List<SubtitleWaiting> series,
  List<SubtitleWaiting> movies,
) {
  final merged = <SubtitleWaiting>[];
  for (var index = 0; index < series.length || index < movies.length; index++) {
    if (index < series.length) merged.add(series[index]);
    if (index < movies.length) merged.add(movies[index]);
  }
  return merged;
}
