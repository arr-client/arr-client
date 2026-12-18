import 'package:core/core.dart';

import 'client_progress_controller.dart';
import 'queue_controller.dart';

final class DownloadTotals {
  const DownloadTotals({
    required this.downloading,
    required this.attention,
    required this.failing,
    this.speed,
    this.firstDone,
  });

  factory DownloadTotals.of(
    Iterable<(InstanceQueue, QueueItem)> rows,
    ClientProgressState clients,
  ) {
    var downloading = 0;
    var attention = 0;
    var failing = false;
    final torrents = <(String, String), DownloadProgress>{};
    for (final (_, item) in rows) {
      switch (QueueEffect.of(item)) {
        case QueueEffect.needsAttention:
          attention += 1;
          if (QueueEffect.severityOf(item) == QueueSeverity.error) {
            failing = true;
          }
        case QueueEffect.downloading:
          downloading += 1;
          if (clients.match(item) case final matched? when _moving(matched)) {
            torrents[(matched.instanceId, matched.hash)] = matched;
          }
        case QueueEffect.none:
          break;
      }
    }
    Duration? first;
    for (final torrent in torrents.values) {
      final eta = torrent.eta;
      if (eta != null && (first == null || eta < first)) first = eta;
    }
    return DownloadTotals(
      downloading: downloading,
      attention: attention,
      failing: failing,
      speed: torrents.isEmpty
          ? null
          : torrents.values.fold<int>(0, (sum, t) => sum + t.downSpeed),
      firstDone: first,
    );
  }

  static bool _moving(DownloadProgress torrent) =>
      torrent.downSpeed > 0 ||
      torrent.state == DownloadState.downloading ||
      torrent.state == DownloadState.stalled;

  final int downloading;

  final int attention;

  final bool failing;

  final int? speed;

  final Duration? firstDone;

  bool get isEmpty => downloading == 0 && attention == 0;
}
