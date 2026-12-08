library;

import 'dart:math' as math;

import 'package:core/core.dart';

const sonarrSortFields = [
  'title',
  'monitoredStatus',
  'network',
  'qualityProfile',
  'nextAiring',
  'previousAiring',
  'added',
  'seasons',
  'episodeProgress',
  'episodeCount',
  'latestSeason',
  'path',
  'size',
  'rating',
  'tags',
  'year',
];

const sonarrQuickFilters = ['continuing', 'ended', 'missing'];

const sonarrFacetFields = [
  facetNetwork,
  facetGenre,
  facetSeriesType,
  facetLanguage,
  facetStatus,
  facetYear,
  facetCertification,
  facetRootFolder,
  facetReleaseGroup,
  facetSeasonCount,
  facetAdded,
  facetNextAiring,
];

Set<String> sonarrFacet(String field, LibraryItem item) {
  if (item is! Series) return const {};
  switch (field) {
    case facetNetwork:
      return _texts([item.network]);
    case facetGenre:
      return _texts(item.genres);
    case facetSeriesType:
      return item.seriesType == SeriesType.unknown
          ? const {}
          : {item.seriesType.name};
    case facetLanguage:
      return _texts([item.originalLanguage]);
    case facetStatus:
      return item.status == SeriesStatus.unknown
          ? const {}
          : {item.status.name};
    case facetYear:
      return _numbers([item.year]);
    case facetCertification:
      return _texts([item.certification]);
    case facetRootFolder:
      return _texts([item.rootFolder]);
    case facetReleaseGroup:
      return _texts(item.releaseGroups);
    case facetSeasonCount:
      return _numbers([item.seasonCount]);
    case facetNextAiring:
      return _texts([nextAiringBucket(item.nextAiring, DateTime.now())]);
    case facetAdded:
      return _texts([addedBucket(item.addedAt, DateTime.now())]);
  }
  return const {};
}

Set<String> _texts(Iterable<String?> values) => {
  for (final value in values)
    if (value != null && value.trim().isNotEmpty) value.trim(),
};

Set<String> _numbers(Iterable<int?> values) => {
  for (final value in values)
    if (value != null) '$value',
};

LibraryFact? sonarrFact(String field, LibraryItem item, LibraryNames names) {
  if (item is! Series) return null;
  switch (field) {
    case 'monitoredStatus':
      return StatusFact(
        monitored: item.monitored,
        continuing: item.status == SeriesStatus.continuing,
      );
    case 'network':
      return _text(item.network);
    case 'qualityProfile':
      return _text(names.profiles[item.qualityProfileId]);
    case 'nextAiring':
      return _date(item.nextAiring);
    case 'previousAiring':
      return _date(item.previousAiring);
    case 'seasons':
      return _count(item.seasonCount);
    case 'episodeProgress':
      return ProgressFact(
        files: item.episodeFileCount,
        episodes: item.episodeCount,
      );
    case 'episodeCount':
      return CountFact(item.totalEpisodeCount);
    case 'latestSeason':
      return _count(
        item.seasons.isEmpty
            ? null
            : item.seasons.map((season) => season.number).reduce(math.max),
      );
    case 'path':
      return _text(item.path);
    case 'rating':
      return item.ratings.isEmpty ? null : RatingFact(item.ratings.first.value);
    case 'tags':
      final tags = [for (final id in item.tagIds) ?names.tags[id]]
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      return _text(tags.join(', '));
  }
  return null;
}

bool sonarrMatches(String filter, LibraryItem item) {
  if (item is! Series) return false;
  return switch (filter) {
    'continuing' => item.status == SeriesStatus.continuing,
    'ended' => item.status == SeriesStatus.ended,
    'missing' => item.episodeCount - item.episodeFileCount > 0,
    _ => true,
  };
}

LibraryFact? _text(String? text) =>
    text == null || text.trim().isEmpty ? null : TextFact(text.trim());

LibraryFact? _date(DateTime? when) => when == null ? null : DateFact(when);

LibraryFact? _count(int? count) => count == null ? null : CountFact(count);
