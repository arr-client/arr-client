library;

import 'package:core/core.dart';

AddCandidate? candidateFor(List<AddCandidate> found, DiscoveryEntry entry) {
  final tvdbId = entry.tvdbId;
  for (final candidate in found) {
    final ids = candidate.externalIds;
    if (ids.tmdbId == entry.tmdbId ||
        (tvdbId != null && ids.tvdbId == tvdbId)) {
      return candidate;
    }
  }
  return null;
}

List<String> lookupTerms(DiscoveryEntry entry) => [
  if (entry.tvdbId case final tvdbId?) 'tvdb:$tvdbId',
  'tmdb:${entry.tmdbId}',
];

Future<Result<AddCandidate, ServiceFailure>> findForAdd(
  LookupProvider lookup,
  DiscoveryEntry entry,
) async {
  ServiceFailure? failure;
  for (final term in lookupTerms(entry)) {
    switch (await lookup.lookup(term)) {
      case Ok(:final value):
        if (candidateFor(value, entry) case final candidate?) {
          return Ok(candidate);
        }
      case Err(:final error):
        failure ??= error;
    }
  }
  return Err(failure ?? const NotFound());
}
