library;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../activity/queue/queue_controller.dart';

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
