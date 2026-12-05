import 'package:core/core.dart';

bool isWaitingRelease(QueueItem item) =>
    (item.downloadId?.isEmpty ?? true) &&
    switch (item.status) {
      QueueStatus.delayed ||
      QueueStatus.downloadClientUnavailable ||
      QueueStatus.fallback => true,
      _ => false,
    };

Object queueGroup(QueueItem item) {
  final download = item.downloadId;
  if (download != null && download.isNotEmpty) return (download: download);
  if (isWaitingRelease(item) && item.title.isNotEmpty) {
    return (title: item.title, parent: item.parent, protocol: item.protocol);
  }
  return (id: item.id);
}
