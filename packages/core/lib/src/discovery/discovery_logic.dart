import 'discovery_shelf.dart';

const discoveryShelfLimit = 20;

const discoverySeedLimit = 5;

List<DiscoverySeed> pickSeeds(
  List<DiscoverySeed> newestFirst, {
  int limit = discoverySeedLimit,
}) => [
  for (final seed in newestFirst)
    if (seed.title.trim().isNotEmpty) seed,
].take(limit).toList();

final _notWord = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

final _trailingYear = RegExp(r'\s*\((?:19|20)\d{2}\)\s*$');

String normalizedTitle(String title) {
  final spaced = title
      .replaceAll(_trailingYear, '')
      .toLowerCase()
      .replaceAll('&', ' and ')
      .replaceAll(_notWord, ' ')
      .trim();
  final bare = spaced.startsWith('the ') ? spaced.substring(4) : spaced;
  return bare.replaceAll(' ', '');
}

bool sameTitleAndYear(String a, int? yearA, String b, int? yearB) =>
    normalizedTitle(a) == normalizedTitle(b) &&
    normalizedTitle(a).isNotEmpty &&
    (yearA == null || yearB == null || yearA == yearB);

List<DiscoveryEntry> notHeld(
  List<DiscoveryEntry> entries,
  DiscoveryHoldings holdings, {
  int limit = discoveryShelfLimit,
}) {
  final seen = <int>{};
  return [
    for (final entry in entries)
      if (!holdings.holds(entry) && seen.add(entry.tmdbId)) entry,
  ].take(limit).toList();
}

List<DiscoveryEntry> rankByRecommenders(
  List<(DiscoverySeed, List<DiscoveryEntry>)> answers,
) {
  final firsts = <int, DiscoveryEntry>{};
  final order = <int, (int, int)>{};
  final pointing = <int, List<String>>{};
  for (final (seedIndex, (seed, entries)) in answers.indexed) {
    for (final (at, entry) in entries.indexed) {
      if (entry.tmdbId == seed.tmdbId) continue;
      firsts.putIfAbsent(entry.tmdbId, () => entry);
      order.putIfAbsent(entry.tmdbId, () => (seedIndex, at));
      final titles = pointing.putIfAbsent(entry.tmdbId, () => []);
      if (!titles.contains(seed.title)) titles.add(seed.title);
    }
  }
  final ids = firsts.keys.toList()
    ..sort((a, b) {
      final byCount = pointing[b]!.length.compareTo(pointing[a]!.length);
      if (byCount != 0) return byCount;
      final (seedA, atA) = order[a]!;
      final (seedB, atB) = order[b]!;
      final bySeed = seedA.compareTo(seedB);
      return bySeed != 0 ? bySeed : atA.compareTo(atB);
    });
  return [for (final id in ids) firsts[id]!.because(pointing[id]!)];
}

List<DiscoveryEntry> mergeShelves(List<List<DiscoveryEntry>> lists) {
  final seen = <int>{};
  final merged = <DiscoveryEntry>[];
  final longest = lists.fold<int>(
    0,
    (most, list) => list.length > most ? list.length : most,
  );
  for (var at = 0; at < longest; at++) {
    for (final list in lists) {
      if (at < list.length && seen.add(list[at].tmdbId)) merged.add(list[at]);
    }
  }
  return merged;
}
