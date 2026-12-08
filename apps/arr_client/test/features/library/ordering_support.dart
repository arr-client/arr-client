library;

import 'package:core/core.dart';

import '../../app/fake_library.dart';

const sonarrFields = [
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

const radarrFields = [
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

const radarrFacets = [
  facetGenre,
  facetStudio,
  facetCertification,
  facetLanguage,
  facetMovieStatus,
  facetCollection,
];

const lidarrFields = [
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

const lidarrFacets = [facetArtistType, facetGenre, facetMetadataProfile];

class ScriptedOrdering extends FakeLibrary implements LibraryOrdering {
  ScriptedOrdering({
    super.itemKind,
    super.items,
    super.serverOptions,
    this.facts = const {},
    this.quick = const {},
    this.facets = const {},
    this.sorts = sonarrFields,
    this.facetNames = const [
      facetNetwork,
      facetGenre,
      facetSeriesType,
      facetLanguage,
      facetStatus,
    ],
  });

  final List<String> sorts;

  final List<String> facetNames;

  final Map<String, Map<String, LibraryFact>> facts;

  final Map<String, Set<String>> quick;

  final Map<String, Map<String, Set<String>>> facets;

  final seenNames = <LibraryNames>[];

  @override
  List<String> get sortFields => sorts;

  @override
  List<String> get quickFilters => quick.keys.toList();

  @override
  LibraryFact? fact(String field, LibraryItem item, LibraryNames names) {
    seenNames.add(names);
    if (field == 'qualityProfile' && facts[field] == null) {
      return switch (names.profiles[item.qualityProfileId]) {
        final name? => TextFact(name),
        null => null,
      };
    }
    return facts[field]?[item.title];
  }

  @override
  List<String> get facetFields => facetNames;

  @override
  Set<String> facet(String field, LibraryItem item) {
    final values = facets[field]?[item.title] ?? const <String>{};
    if (!instanceFacets.contains(field)) return values;
    return {
      for (final value in values)
        InstanceOptionId(item.ref.instanceId, int.parse(value)).facetValue,
    };
  }

  @override
  bool matches(String filter, LibraryItem item) =>
      quick[filter]?.contains(item.title) ?? false;
}
