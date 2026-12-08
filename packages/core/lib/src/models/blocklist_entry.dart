import 'download_protocol.dart';
import 'item_ref.dart';
import 'media_image.dart';
import 'media_kind.dart';
import 'quality.dart';

final class BlocklistEntry {
  const BlocklistEntry({
    required this.id,
    required this.sourceTitle,
    required this.date,
    this.itemRef,
    this.quality,
    this.reason,
    this.protocol = DownloadProtocol.unknown,
    this.indexer,
    this.seriesTitle,
    this.subjectKind,
    this.images = const [],
  });

  final int id;

  final ItemRef? itemRef;

  final String sourceTitle;

  final DateTime date;

  final Quality? quality;

  final String? reason;

  final DownloadProtocol protocol;

  final String? indexer;

  final String? seriesTitle;

  final MediaKind? subjectKind;

  final List<MediaImage> images;
}
