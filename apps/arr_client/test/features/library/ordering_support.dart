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

class ScriptedOrdering extends FakeLibrary implements LibraryOrdering {
  ScriptedOrdering({
    super.items,
    super.serverOptions,
    this.facts = const {},
    this.quick = const {},
    this.facets = const {},
  });

  final Map<String, Map<String, LibraryFact>> facts;

  final Map<String, Set<String>> quick;

  final Map<String, Map<String, Set<String>>> facets;

  final seenNames = <LibraryNames>[];

  @override
  List<String> get sortFields => sonarrFields;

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
  List<String> get facetFields => const [
    facetNetwork,
    facetGenre,
    facetSeriesType,
    facetLanguage,
    facetStatus,
  ];

  @override
  Set<String> facet(String field, LibraryItem item) =>
      facets[field]?[item.title] ?? const {};

  @override
  bool matches(String filter, LibraryItem item) =>
      quick[filter]?.contains(item.title) ?? false;
}
