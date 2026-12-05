import '../models/add_candidate.dart';
import '../module/capabilities/lookup_provider.dart';
import '../module/result.dart';
import '../module/service_failure.dart';
import 'discovery_logic.dart';
import 'discovery_shelf.dart';

AddCandidate? candidateFor(
  List<AddCandidate> found,
  DiscoveryEntry entry, {
  bool onlyOneWillDo = false,
}) {
  final tvdbId = entry.tvdbId;
  for (final candidate in found) {
    final ids = candidate.externalIds;
    if (ids.tmdbId == entry.tmdbId ||
        (tvdbId != null && ids.tvdbId == tvdbId)) {
      return candidate;
    }
  }
  final named = [
    for (final candidate in found)
      if (sameTitleAndYear(
        candidate.title,
        candidate.year,
        entry.title,
        entry.year,
      ))
        candidate,
  ];
  if (named.isNotEmpty) return named.first;
  if (onlyOneWillDo && found.length == 1 && _noIds(found.first)) {
    return found.first;
  }
  return null;
}

bool _noIds(AddCandidate candidate) => candidate.externalIds.tmdbId == null;

List<String> lookupTerms(DiscoveryEntry entry) => [
  if (entry.tvdbId case final tvdbId?) 'tvdb:$tvdbId',
  'tmdb:${entry.tmdbId}',
  entry.title,
];

Future<Result<AddCandidate, ServiceFailure>> findForAdd(
  LookupProvider lookup,
  DiscoveryEntry entry,
) async {
  ServiceFailure? failure;
  for (final term in lookupTerms(entry)) {
    switch (await lookup.lookup(term)) {
      case Ok(:final value):
        final byId = term.startsWith('tmdb:');
        if (candidateFor(value, entry, onlyOneWillDo: byId)
            case final candidate?) {
          return Ok(candidate);
        }
      case Err(:final error):
        failure ??= error;
    }
  }
  return Err(failure ?? const NotFound());
}
