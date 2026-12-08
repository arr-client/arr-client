import 'history_event_type.dart';
import 'item_ref.dart';
import 'media_image.dart';
import 'quality.dart';
import 'queue_episode.dart';

final class HistoryEvent {
  const HistoryEvent({
    required this.id,
    required this.eventType,
    required this.date,
    required this.sourceTitle,
    this.itemRef,
    this.downloadId,
    this.episode,
    this.details = const {},
    this.seriesTitle,
    this.quality,
    this.languages = const [],
    this.customFormats = const [],
    this.customFormatScore,
    this.images = const [],
  });

  final int id;

  final HistoryEventType eventType;

  final DateTime date;

  final ItemRef? itemRef;

  final String? downloadId;

  final QueueEpisode? episode;

  final String sourceTitle;

  final Map<String, String> details;

  int? get fileSize => switch (int.tryParse(details['size'] ?? '')) {
    final size? when size > 0 => size,
    _ => null,
  };

  final String? seriesTitle;

  final Quality? quality;

  final List<String> languages;

  final List<String> customFormats;

  final int? customFormatScore;

  final List<MediaImage> images;
}
