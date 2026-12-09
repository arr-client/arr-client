library;

import 'package:core/core.dart';

const authorSortFields = [
  'title',
  'lastName',
  'monitoredStatus',
  'qualityProfile',
  'metadataProfile',
  'nextBook',
  'lastBook',
  'added',
  'books',
  'bookProgress',
  'size',
  'rating',
  'path',
  'tags',
];

const authorQuickFilters = ['missing', 'continuing', 'ended'];

const authorFacetFields = [facetGenre, facetMetadataProfile];

const bookSortFields = [
  'title',
  'author',
  'releaseDate',
  'added',
  'rating',
  'size',
];

const bookQuickFilters = ['missing', 'wanted'];

const bookFacetFields = [facetGenre];

Set<String> authorFacet(String field, LibraryItem item) {
  if (item is! Author) return const {};
  return switch (field) {
    facetGenre => _texts(item.genres),
    facetMetadataProfile => {
      if (item.metadataProfileId case final id?)
        InstanceOptionId(item.ref.instanceId, id).facetValue,
    },
    _ => const {},
  };
}

LibraryFact? authorFact(String field, LibraryItem item, LibraryNames names) {
  if (item is! Author) return null;
  switch (field) {
    case 'lastName':
      return _text(item.sortNameLastFirst);
    case 'monitoredStatus':
      return StatusFact(
        monitored: item.monitored,
        continuing: item.status == SeriesStatus.continuing,
      );
    case 'qualityProfile':
      return _text(names.profiles[item.qualityProfileId]);
    case 'metadataProfile':
      return _text(names.metadataProfiles[item.metadataProfileId]);
    case 'nextBook':
      return _date(item.nextBook);
    case 'lastBook':
      return _date(item.lastBook);
    case 'books':
      return CountFact(item.bookCount);
    case 'bookProgress':
      return ProgressFact(
        files: item.availableBookCount,
        episodes: item.bookCount,
      );
    case 'rating':
      return _rating(item.ratings);
    case 'path':
      return _text(item.path);
    case 'tags':
      final tags = [for (final id in item.tagIds) ?names.tags[id]]
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      return _text(tags.join(', '));
  }
  return null;
}

bool authorMatches(String filter, LibraryItem item) {
  if (item is! Author) return false;
  return switch (filter) {
    'continuing' => item.status == SeriesStatus.continuing,
    'ended' => item.status == SeriesStatus.ended,
    'missing' => item.bookCount > item.availableBookCount,
    _ => true,
  };
}

Set<String> bookFacet(String field, LibraryItem item) =>
    item is Book && field == facetGenre ? _texts(item.genres) : const {};

LibraryFact? bookFact(String field, LibraryItem item) {
  if (item is! Book) return null;
  return switch (field) {
    'author' => _text(item.parentSortTitle ?? item.parentTitle),
    'releaseDate' => _date(item.releaseDate),
    'rating' => _rating(item.ratings),
    _ => null,
  };
}

bool bookMatches(String filter, LibraryItem item, DateTime now) {
  if (item is! Book) return false;
  final missing = item.monitored && !item.hasFile;
  return switch (filter) {
    'missing' => missing,
    'wanted' => missing && (item.releaseDate?.isBefore(now) ?? false),
    _ => true,
  };
}

Set<String> _texts(Iterable<String> values) => {
  for (final value in values)
    if (value.trim().isNotEmpty) value.trim(),
};

LibraryFact? _text(String? text) =>
    text == null || text.trim().isEmpty ? null : TextFact(text.trim());

LibraryFact? _date(DateTime? when) => when == null ? null : DateFact(when);

LibraryFact? _rating(List<Rating> ratings) {
  final rating = ratings.where((rating) => rating.value > 0).firstOrNull;
  return rating == null ? null : RatingFact(rating.value);
}
