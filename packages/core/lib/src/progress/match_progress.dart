import '../models/download_progress.dart';
import '../models/queue_item.dart';

DownloadProgress? matchProgress(
  QueueItem item,
  Iterable<DownloadProgress> torrents,
) {
  final id = item.downloadId?.toLowerCase();
  if (id == null || id.isEmpty) return null;
  for (final torrent in torrents) {
    if (torrent.hash.toLowerCase() == id ||
        torrent.infohashV1?.toLowerCase() == id) {
      return torrent;
    }
  }
  return null;
}
