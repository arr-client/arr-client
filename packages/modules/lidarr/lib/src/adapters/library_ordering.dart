library;

import 'package:core/core.dart';

const lidarrSortFields = [
  'title',
  'monitoredStatus',
  'qualityProfile',
  'metadataProfile',
  'lastAlbum',
  'nextAlbum',
  'added',
  'albums',
  'tracks',
  'trackProgress',
  'size',
  'path',
  'tags',
];

const lidarrQuickFilters = ['missing', 'continuing', 'ended'];

const lidarrFacetFields = [facetArtistType, facetGenre, facetMetadataProfile];

Set<String> lidarrFacet(String field, LibraryItem item) {
  if (item is! Artist) return const {};
  switch (field) {
    case facetArtistType:
      return _texts([item.artistType]);
    case facetGenre:
      return _texts(item.genres);
    case facetMetadataProfile:
      return {
        if (item.metadataProfileId case final id?)
          InstanceOptionId(item.ref.instanceId, id).facetValue,
      };
  }
  return const {};
}

Set<String> _texts(Iterable<String?> values) => {
  for (final value in values)
    if (value != null && value.trim().isNotEmpty) value.trim(),
};

LibraryFact? lidarrFact(String field, LibraryItem item, LibraryNames names) {
  if (item is! Artist) return null;
  switch (field) {
    case 'monitoredStatus':
      return StatusFact(
        monitored: item.monitored,
        continuing: item.status == SeriesStatus.continuing,
      );
    case 'qualityProfile':
      return _text(names.profiles[item.qualityProfileId]);
    case 'metadataProfile':
      return _text(names.metadataProfiles[item.metadataProfileId]);
    case 'lastAlbum':
      return _date(item.lastAlbum);
    case 'nextAlbum':
      return _date(item.nextAlbum);
    case 'albums':
      return CountFact(item.albumCount);
    case 'tracks':
      return CountFact(item.trackCount);
    case 'trackProgress':
      return ProgressFact(
        files: item.trackFileCount,
        episodes: item.trackCount,
      );
    case 'path':
      return _text(item.path);
    case 'tags':
      final tags = [for (final id in item.tagIds) ?names.tags[id]]
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      return _text(tags.join(', '));
  }
  return null;
}

bool lidarrMatches(String filter, LibraryItem item) {
  if (item is! Artist) return false;
  return switch (filter) {
    'continuing' => item.status == SeriesStatus.continuing,
    'ended' => item.status == SeriesStatus.ended,
    'missing' => item.trackCount - item.trackFileCount > 0,
    _ => true,
  };
}

LibraryFact? _text(String? text) =>
    text == null || text.trim().isEmpty ? null : TextFact(text.trim());

LibraryFact? _date(DateTime? when) => when == null ? null : DateFact(when);
