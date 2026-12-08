import 'download_protocol.dart';
import 'item_ref.dart';
import 'quality.dart';
import 'queue_album.dart';
import 'queue_book.dart';
import 'queue_details.dart';
import 'queue_episode.dart';
import 'queue_movie.dart';
import 'queue_severity.dart';
import 'queue_status.dart';
import 'tracked_state.dart';

final class QueueItem {
  const QueueItem({
    required this.id,
    required this.title,
    required this.status,
    required this.trackedState,
    required this.severity,
    required this.progress,
    required this.sizeLeft,
    required this.protocol,
    this.downloadId,
    this.itemRef,
    this.parent,
    this.eta,
    this.quality,
    this.downloadClient,
    this.messages = const [],
    this.needsManualImport = false,
    this.episode,
    this.size = 0,
    this.details,
    this.movie,
    this.album,
    this.book,
  }) : assert(progress >= 0 && progress <= 1, 'progress is from 0 to 1');

  static double progressFrom({required num size, required num sizeLeft}) {
    if (!(size > 0)) return 0;
    final fraction = (size - sizeLeft) / size;
    return fraction.isNaN ? 0 : fraction.clamp(0, 1).toDouble();
  }

  final int id;

  final String? downloadId;

  final ItemRef? itemRef;

  final ItemRef? parent;

  final String title;

  final QueueStatus status;

  final TrackedState trackedState;

  final QueueSeverity severity;

  final List<String> messages;

  final double progress;

  final int sizeLeft;

  final Duration? eta;

  final Quality? quality;

  final String? downloadClient;

  final DownloadProtocol protocol;

  final bool needsManualImport;

  final QueueEpisode? episode;

  final int size;

  final QueueDetails? details;

  final QueueMovie? movie;

  final QueueAlbum? album;

  final QueueBook? book;
}
