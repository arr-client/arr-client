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

final class MovieDownload {
  const MovieDownload({required this.effect, required this.percent});

  final QueueEffect effect;
  final int percent;

  bool get isDownloading => effect == QueueEffect.downloading;

  @override
  bool operator ==(Object other) =>
      other is MovieDownload &&
      other.effect == effect &&
      other.percent == percent;

  @override
  int get hashCode => Object.hash(effect, percent);
}

final class MovieDownloads {
  const MovieDownloads([this.downloads = const {}]);

  factory MovieDownloads.of(Iterable<QueueItem> queue) {
    final entries = <ItemRef, List<QueueItem>>{};
    for (final item in queue) {
      final movie = item.itemRef;
      if (movie == null || movie.kind != MediaKind.movie) continue;
      (entries[movie] ??= []).add(item);
    }
    final downloads = <ItemRef, MovieDownload>{};
    for (final MapEntry(:key, :value) in entries.entries) {
      final effect = QueueEffect.ofAll(value);
      if (effect == QueueEffect.none) continue;
      final moving = [
        for (final item in value)
          if (QueueEffect.of(item) == QueueEffect.downloading) item,
      ];
      final size = moving.fold(0, (sum, item) => sum + item.size);
      final left = moving.fold(0, (sum, item) => sum + item.sizeLeft);
      downloads[key] = MovieDownload(
        effect: effect,
        percent: size > 0 ? percentOf(size - left, size) : 0,
      );
    }
    return MovieDownloads(downloads);
  }

  final Map<ItemRef, MovieDownload> downloads;

  bool get hasProgress => downloads.values.any((value) => value.isDownloading);

  MovieDownload? of(ItemRef movie) => downloads[movie];

  @override
  bool operator ==(Object other) =>
      other is MovieDownloads && mapEquals(other.downloads, downloads);

  @override
  int get hashCode => Object.hashAllUnordered(
    downloads.entries.map((entry) => Object.hash(entry.key, entry.value)),
  );
}

final movieDownloadsProvider = Provider<MovieDownloads>((ref) {
  final queues = ref.watch(queueProvider).queues;
  return MovieDownloads.of([
    for (final queue in queues)
      if (!queue.isStale) ...?queue.items,
  ]);
});
