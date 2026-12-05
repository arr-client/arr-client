library;

import 'package:core/core.dart';

enum SeriesLinkSite { tvdb, imdb, tmdb, tvMaze, trakt, mdbList }

final class SeriesLink {
  const SeriesLink(this.site, this.url);

  final SeriesLinkSite site;

  final Uri url;
}

List<SeriesLink> seriesLinks(SeriesIds ids) {
  final tvdb = ids.tvdb;
  final imdb = ids.imdb;
  final tmdb = ids.tmdb;
  final tvMaze = ids.tvMaze;
  return [
    if (tvdb != null)
      SeriesLink(
        SeriesLinkSite.tvdb,
        Uri.https('thetvdb.com', '/', {'tab': 'series', 'id': '$tvdb'}),
      ),
    if (imdb != null)
      SeriesLink(
        SeriesLinkSite.imdb,
        Uri.https('www.imdb.com', '/title/$imdb/'),
      ),
    if (tmdb != null)
      SeriesLink(
        SeriesLinkSite.tmdb,
        Uri.https('www.themoviedb.org', '/tv/$tmdb'),
      ),
    if (tvMaze != null)
      SeriesLink(
        SeriesLinkSite.tvMaze,
        Uri.https('www.tvmaze.com', '/shows/$tvMaze'),
      ),
    if (tvdb != null)
      SeriesLink(
        SeriesLinkSite.trakt,
        Uri.https('trakt.tv', '/search/tvdb/$tvdb', {'id_type': 'show'}),
      ),
    if (tvdb != null)
      SeriesLink(
        SeriesLinkSite.mdbList,
        Uri.https('mdblist.com', '/', {'tvdbid': '$tvdb'}),
      ),
  ];
}

typedef RunningYears = ({int start, int? end, bool open});

RunningYears? runningYears(Series series) {
  final start = series.year ?? series.firstAired?.year;
  if (start == null) return null;
  if (series.status != SeriesStatus.ended) {
    return (start: start, end: null, open: true);
  }
  final end = series.lastAired?.year;
  if (end == null || end <= start) {
    return (start: start, end: null, open: false);
  }
  return (start: start, end: end, open: false);
}

enum RelativeUnit { today, tomorrow, yesterday, days, months, years }

typedef RelativeDate = ({RelativeUnit unit, int count, bool future});

RelativeDate relativeDate(DateTime date, DateTime now) {
  final local = date.toLocal();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final days = DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  final future = days > 0;
  final away = days.abs();
  if (days == 0) return (unit: RelativeUnit.today, count: 0, future: false);
  if (away == 1) {
    return (
      unit: future ? RelativeUnit.tomorrow : RelativeUnit.yesterday,
      count: 1,
      future: future,
    );
  }
  if (away < 90) return (unit: RelativeUnit.days, count: away, future: future);
  if (away < 730) {
    return (unit: RelativeUnit.months, count: away ~/ 30, future: future);
  }
  return (unit: RelativeUnit.years, count: away ~/ 365, future: future);
}
