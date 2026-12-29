import 'package:core/core.dart';

import 'search_hit.dart';

typedef SearchSource = (CapabilityKind, String instanceId);

typedef SearchFailure = ({ServiceFailure failure, Set<MediaKind> kinds});

final class SearchState {
  const SearchState({
    this.term = '',
    this.hits = const [],
    this.pending = const {},
    this.failures = const {},
    this.people = const [],
  });

  final String term;

  final List<SearchHit> hits;

  final List<PersonHit> people;

  final Map<SearchSource, Set<MediaKind>> pending;

  final Map<SearchSource, SearchFailure> failures;

  bool get isSearching => pending.isNotEmpty;

  List<SearchHit> of(MediaKind kind) => [
    for (final hit in hits)
      if (hit.kind == kind) hit,
  ];
}
