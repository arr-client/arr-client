library;

import '../models/item_ref.dart';
import '../models/item_state.dart';
import '../models/library_item.dart';

const unopenedWindow = Duration(days: 7);

final class SeenMark {
  const SeenMark({required this.seenAt, required this.fileCount});

  final DateTime seenAt;

  final int fileCount;

  @override
  bool operator ==(Object other) =>
      other is SeenMark &&
      other.seenAt == seenAt &&
      other.fileCount == fileCount;

  @override
  int get hashCode => Object.hash(seenAt, fileCount);
}

final class SeriesNews {
  const SeriesNews({required this.newCount, required this.caughtUp});

  factory SeriesNews.of(
    Series series,
    SeenMark? seen, {
    required DateTime now,
  }) {
    final count = newEpisodeCount(series, seen, now: now);
    return SeriesNews(
      newCount: count,
      caughtUp: count == 0 && series.state == ItemState.downloaded,
    );
  }

  static const none = SeriesNews(newCount: 0, caughtUp: false);

  final int newCount;

  final bool caughtUp;

  bool get hasNew => newCount > 0;

  @override
  bool operator ==(Object other) =>
      other is SeriesNews &&
      other.newCount == newCount &&
      other.caughtUp == caughtUp;

  @override
  int get hashCode => Object.hash(newCount, caughtUp);
}

int newEpisodeCount(Series series, SeenMark? seen, {required DateTime now}) {
  final files = series.episodeFileCount;
  if (seen != null) return files > seen.fileCount ? files - seen.fileCount : 0;
  final added = series.addedAt;
  if (added == null || files <= 0) return 0;
  return now.difference(added) < unopenedWindow ? files : 0;
}

Set<ItemRef> newEpisodes(Iterable<Episode> episodes, int count) {
  if (count <= 0) return const {};
  final withFile = [
    for (final episode in episodes)
      if (episode.hasFile) episode,
  ];
  final order = List<int>.generate(withFile.length, (index) => index)
    ..sort((a, b) {
      final left = withFile[a].file?.addedAt;
      final right = withFile[b].file?.addedAt;
      if (left == null || right == null) {
        if (left == right) return a.compareTo(b);
        return left == null ? 1 : -1;
      }
      final newer = right.compareTo(left);
      return newer != 0 ? newer : a.compareTo(b);
    });
  return {for (final index in order.take(count)) withFile[index].ref};
}
