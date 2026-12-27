library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

const seriesRailLimit = 20;

const seriesFacetChipLimit = 24;

const seriesFacetTarget = 48.0;

typedef SeriesLibrary = ({List<Series> series, DateTime? staleSince});

typedef SeriesFacet = ({String name, int count});

enum SeriesFacetKind { genre, network }

final seriesLibraryProvider = FutureProvider.autoDispose
    .family<Result<SeriesLibrary, ServiceFailure>, String>((
      ref,
      instanceId,
    ) async {
      final library = ref
          .watch(scopeProvider)
          ?.instance(instanceId)
          ?.capability(CapabilityKind.library);
      if (library == null) return const Err(NotFound());
      try {
        switch (await library.list()) {
          case Ok(:final value):
            return Ok((
              series: value.whereType<Series>().toList(),
              staleSince: null,
            ));
          case Err(:final error):
            if (await library.cachedList() case Ok(
              value: Cached(:final value, :final fetchedAt),
            )) {
              return Ok((
                series: value.whereType<Series>().toList(),
                staleSince: fetchedAt,
              ));
            }
            return Err(error);
        }
      } on Object {
        return const Err(MalformedResponse());
      }
    });

DateTime _never() => DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

List<Series> recentlyAdded(
  Iterable<Series> series, {
  int limit = seriesRailLimit,
}) {
  final sorted =
      [
        for (final item in series)
          if (item.addedAt != null) item,
      ]..sort((a, b) {
        final byAdded = (b.addedAt ?? _never()).compareTo(
          a.addedAt ?? _never(),
        );
        return byAdded != 0 ? byAdded : a.sortTitle.compareTo(b.sortTitle);
      });
  return sorted.take(limit).toList();
}

List<Series> returningSoon(
  Iterable<Series> series,
  DateTime now, {
  int limit = seriesRailLimit,
}) {
  final sorted =
      [
        for (final item in series)
          if (item.status == SeriesStatus.continuing &&
              item.nextAiring != null &&
              !item.nextAiring!.isBefore(now))
            item,
      ]..sort((a, b) {
        final byDate = a.nextAiring!.compareTo(b.nextAiring!);
        return byDate != 0 ? byDate : a.sortTitle.compareTo(b.sortTitle);
      });
  return sorted.take(limit).toList();
}

List<Series> endedSeries(
  Iterable<Series> series, {
  int limit = seriesRailLimit,
}) {
  final sorted =
      [
        for (final item in series)
          if (item.status == SeriesStatus.ended) item,
      ]..sort((a, b) {
        final byAired = (b.lastAired ?? _never()).compareTo(
          a.lastAired ?? _never(),
        );
        return byAired != 0 ? byAired : a.sortTitle.compareTo(b.sortTitle);
      });
  return sorted.take(limit).toList();
}

String _key(String name) => name.trim().toLowerCase();

Iterable<String> _namesOf(Series series, SeriesFacetKind kind) =>
    switch (kind) {
      SeriesFacetKind.genre => series.genres,
      SeriesFacetKind.network => [?series.network],
    };

List<SeriesFacet> facetsOf(Iterable<Series> series, SeriesFacetKind kind) {
  final names = <String, String>{};
  final counts = <String, int>{};
  for (final item in series) {
    final seen = <String>{};
    for (final name in _namesOf(item, kind)) {
      final key = _key(name);
      if (key.isEmpty || !seen.add(key)) continue;
      names.putIfAbsent(key, () => name.trim());
      counts.update(key, (count) => count + 1, ifAbsent: () => 1);
    }
  }
  return [
    for (final entry in counts.entries)
      (name: names[entry.key]!, count: entry.value),
  ]..sort((a, b) {
    final byCount = b.count.compareTo(a.count);
    return byCount != 0
        ? byCount
        : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
}

List<Series> seriesOfFacet(
  Iterable<Series> series,
  SeriesFacetKind kind,
  String name,
) {
  final wanted = _key(name);
  return [
    for (final item in series)
      if (_namesOf(item, kind).any((candidate) => _key(candidate) == wanted))
        item,
  ]..sort(
    (a, b) => a.sortTitle.toLowerCase().compareTo(b.sortTitle.toLowerCase()),
  );
}
