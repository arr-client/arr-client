library;

import 'package:core/core.dart';

import 'search_hit.dart';

enum SearchStanding {
  inLibrary,
  available,
  partlyAvailable,
  requested,
  add,
  request;

  bool get held => this == inLibrary || this == available;
}

enum SearchFilter {
  all,
  notInLibrary,
  inLibrary;

  bool admits(SearchHit hit) {
    final held = searchStandingOf(hit)?.held ?? false;
    return switch (this) {
      SearchFilter.all => true,
      SearchFilter.notInLibrary => !held,
      SearchFilter.inLibrary => held,
    };
  }
}

SearchStanding? searchStandingOf(SearchHit hit) {
  if (hit.existingRefs.isNotEmpty) return SearchStanding.inLibrary;
  final found = hit.discovered.values;
  final availabilities = [
    for (final title in found) ...[title.availability, title.availability4k],
  ];
  if (availabilities.contains(Availability.available)) {
    return SearchStanding.available;
  }
  if (availabilities.contains(Availability.partial)) {
    return SearchStanding.partlyAvailable;
  }
  final asked =
      availabilities.any(
        (one) => one == Availability.pending || one == Availability.processing,
      ) ||
      found.any(
        (title) =>
            title.hasActiveRequest ||
            title.requestStatus == RequestStatus.pending ||
            title.requestStatus == RequestStatus.approved ||
            title.requestStatus4k == RequestStatus.pending ||
            title.requestStatus4k == RequestStatus.approved,
      );
  if (asked) return SearchStanding.requested;
  if (hit.canAdd) return SearchStanding.add;
  if (found.isNotEmpty) return SearchStanding.request;
  return null;
}

List<SearchHit> filteredHits(List<SearchHit> hits, SearchFilter filter) =>
    filter == SearchFilter.all
    ? hits
    : [
        for (final hit in hits)
          if (filter.admits(hit)) hit,
      ];
