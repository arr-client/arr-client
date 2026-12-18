library;

import 'package:core/core.dart';

import '../models/movie_record.dart';

const radarrSortFields = [
  'title',
  'monitoredStatus',
  'added',
  'year',
  'size',
  'rating',
  'runtime',
  'inCinemas',
  'digitalRelease',
  'physicalRelease',
  'qualityProfile',
  'tags',
  'path',
];

const radarrQuickFilters = [
  'missing',
  'downloaded',
  'belowCutoff',
  'released',
  'wanted',
];

const radarrFacetFields = [
  facetGenre,
  facetStudio,
  facetCertification,
  facetLanguage,
  facetMovieStatus,
  facetCollection,
  facetYear,
  facetRootFolder,
  facetAdded,
];

Set<String> radarrFacet(String field, LibraryItem item) {
  if (item is! Movie) return const {};
  switch (field) {
    case facetGenre:
      return _texts(item.genres);
    case facetStudio:
      return _texts([item.studio]);
    case facetCertification:
      return _texts([item.certification]);
    case facetLanguage:
      return _texts([item.originalLanguage]);
    case facetMovieStatus:
      return item.status == MovieStatus.unknown ? const {} : {item.status.name};
    case facetCollection:
      return _texts([item.collection]);
    case facetYear:
      return _numbers([item.year]);
    case facetRootFolder:
      return _texts([item.rootFolder]);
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

LibraryFact? radarrFact(String field, LibraryItem item, LibraryNames names) {
  if (item is! Movie) return null;
  switch (field) {
    case 'monitoredStatus':
      return MovieStatusFact(monitored: item.monitored, status: item.status);
    case 'rating':
      for (final rating in item.ratings) {
        if (rating.value > 0) return RatingFact(rating.value);
      }
      return null;
    case 'runtime':
      return switch (item.runtime) {
        final runtime? => CountFact(runtime.inMinutes),
        null => null,
      };
    case 'inCinemas':
      return _date(item.inCinemas);
    case 'digitalRelease':
      return _date(item.digitalRelease);
    case 'physicalRelease':
      return _date(item.physicalRelease);
    case 'qualityProfile':
      return _text(names.profiles[item.qualityProfileId]);
    case 'path':
      return _text(item.path);
    case 'tags':
      final tags = [for (final id in item.tagIds) ?names.tags[id]]
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      return _text(tags.join(', '));
  }
  return null;
}

bool radarrMatches(String filter, LibraryItem item) {
  if (item is! Movie) return false;
  return switch (filter) {
    'downloaded' => item.hasFile,
    'belowCutoff' => item.belowCutoff,
    'released' => movieReleased(item.available),
    'wanted' => item.monitored && !item.hasFile,
    'missing' =>
      item.monitored && movieReleased(item.available) && !item.hasFile,
    _ => true,
  };
}

LibraryFact? _text(String? text) =>
    text == null || text.trim().isEmpty ? null : TextFact(text.trim());

LibraryFact? _date(DateTime? when) => when == null ? null : DateFact(when);
