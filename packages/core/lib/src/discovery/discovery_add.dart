import '../models/add_candidate.dart';
import '../module/capabilities/lookup_provider.dart';
import '../module/result.dart';
import '../module/service_failure.dart';
import 'discovery_logic.dart';
import 'discovery_shelf.dart';

sealed class AddLookup {
  const AddLookup();
}

final class AddFound extends AddLookup {
  const AddFound(this.candidate);

  final AddCandidate candidate;
}

final class AddAmbiguous extends AddLookup {
  const AddAmbiguous(this.term);

  final String term;
}

final class AddMissing extends AddLookup {
  const AddMissing(this.failure);

  final ServiceFailure failure;
}

AddCandidate? candidateById(List<AddCandidate> found, DiscoveryEntry entry) {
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

List<AddCandidate> candidatesByTitle(
  List<AddCandidate> found,
  DiscoveryEntry entry,
) => [
  for (final candidate in found)
    if (sameTitleAndYear(
      candidate.title,
      candidate.year,
      entry.title,
      entry.year,
    ))
      candidate,
];

List<String> lookupTerms(DiscoveryEntry entry) => [
  if (entry.tvdbId case final tvdbId?) 'tvdb:$tvdbId',
  'tmdb:${entry.tmdbId}',
  entry.title,
];

Future<AddLookup> findForAdd(
  LookupProvider lookup,
  DiscoveryEntry entry,
) async {
  ServiceFailure? failure;
  for (final term in lookupTerms(entry)) {
    switch (await lookup.lookup(term)) {
      case Ok(:final value):
        if (candidateById(value, entry) case final candidate?) {
          return AddFound(candidate);
        }
        final named = candidatesByTitle(value, entry);
        if (named.length == 1) return AddFound(named.single);
        if (named.length > 1) return AddAmbiguous(entry.title);
      case Err(:final error):
        failure ??= error;
    }
  }
  return AddMissing(failure ?? const NotFound());
}
