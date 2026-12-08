import 'package:core/core.dart';

enum MatchKind { exact, guess }

final _yearSuffix = RegExp(r'[\s._-]*[(\[]?((?:19|20)\d{2})[)\]]?$');

String normalisedName(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();

({String title, int? year}) folderTitle(String folderName) {
  final trimmed = folderName.trim();
  final found = _yearSuffix.firstMatch(trimmed);
  if (found == null || found.start == 0) return (title: trimmed, year: null);
  return (
    title: trimmed.substring(0, found.start).trim(),
    year: int.parse(found[1]!),
  );
}

({AddCandidate? best, MatchKind? kind}) bestMatch(
  String folderName,
  List<AddCandidate> candidates, {
  bool unclearIsGuess = false,
}) {
  if (candidates.isEmpty) return (best: null, kind: null);
  final (:title, :year) = folderTitle(folderName);
  final wanted = normalisedName(title);
  final whole = normalisedName(folderName);
  bool same(AddCandidate candidate) {
    final name = normalisedName(candidate.title);
    if (name == whole) return true;
    if (name != wanted) return false;
    return year == null || candidate.year == null || candidate.year == year;
  }

  final named = candidates.where(same).toList();
  final dated = unclearIsGuess && year != null
      ? named.where((candidate) => candidate.year == year).toList()
      : named;
  final pool = dated.isNotEmpty ? dated : named;
  if (pool.isNotEmpty) {
    return (
      best: pool.first,
      kind: pool.length == 1 || !unclearIsGuess
          ? MatchKind.exact
          : MatchKind.guess,
    );
  }
  return (best: candidates.first, kind: MatchKind.guess);
}

bool inLibrary(AddCandidate candidate) => candidate.existingRefs.isNotEmpty;

int? tvdbOf(AddCandidate candidate) => candidate.externalIds.tvdbId;

Object? identityOf(AddCandidate candidate) => switch (candidate.kind) {
  MediaKind.movie => candidate.externalIds.tmdbId,
  MediaKind.artist => candidate.externalIds.musicBrainzId,
  _ => candidate.externalIds.tvdbId,
};
