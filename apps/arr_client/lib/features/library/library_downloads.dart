library;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../activity/queue/queue_controller.dart';
import '../home/dashboard/dashboard_logic.dart' show percentOf;

final class SeriesDownloads {
  const SeriesDownloads([this.counts = const {}]);

  factory SeriesDownloads.of(Iterable<QueueItem> queue) {
    final episodes = <ItemRef, Set<Object>>{};
    for (final item in queue) {
      final series = item.parent;
      if (series == null || QueueEffect.of(item) != QueueEffect.downloading) {
        continue;
      }
      (episodes[series] ??= {}).add(item.itemRef ?? item.id);
    }
    return SeriesDownloads({
      for (final MapEntry(:key, :value) in episodes.entries) key: value.length,
    });
  }

  final Map<ItemRef, int> counts;

  int of(ItemRef series) => counts[series] ?? 0;

  @override
  bool operator ==(Object other) =>
      other is SeriesDownloads && mapEquals(other.counts, counts);

  @override
  int get hashCode => Object.hashAllUnordered(
    counts.entries.map((entry) => Object.hash(entry.key, entry.value)),
  );
}

final seriesDownloadsProvider = Provider<SeriesDownloads>((ref) {
  final queues = ref.watch(queueProvider).queues;
  return SeriesDownloads.of([for (final queue in queues) ...?queue.items]);
});

final class MovieDownloads {
  const MovieDownloads([this.percents = const {}]);

  factory MovieDownloads.of(Iterable<QueueItem> queue) {
    final parts = <ItemRef, ({int size, int left})>{};
    for (final item in queue) {
      final movie = item.itemRef;
      if (movie == null ||
          movie.kind != MediaKind.movie ||
          QueueEffect.of(item) != QueueEffect.downloading) {
        continue;
      }
      final before = parts[movie] ?? (size: 0, left: 0);
      parts[movie] = (
        size: before.size + item.size,
        left: before.left + item.sizeLeft,
      );
    }
    return MovieDownloads({
      for (final MapEntry(:key, :value) in parts.entries)
        key: value.size > 0
            ? percentOf(value.size - value.left, value.size)
            : 0,
    });
  }

  final Map<ItemRef, int> percents;

  bool get isEmpty => percents.isEmpty;

  int? of(ItemRef movie) => percents[movie];

  @override
  bool operator ==(Object other) =>
      other is MovieDownloads && mapEquals(other.percents, percents);

  @override
  int get hashCode => Object.hashAllUnordered(
    percents.entries.map((entry) => Object.hash(entry.key, entry.value)),
  );
}

final movieDownloadsProvider = Provider<MovieDownloads>((ref) {
  final queues = ref.watch(queueProvider).queues;
  return MovieDownloads.of([for (final queue in queues) ...?queue.items]);
});
