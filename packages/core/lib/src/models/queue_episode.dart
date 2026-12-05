import 'media_image.dart';
import 'series_type.dart';

final class QueueEpisode {
  const QueueEpisode({
    required this.seasonNumber,
    required this.episodeNumber,
    this.seriesType = SeriesType.standard,
    this.absoluteEpisodeNumber,
    this.airDay,
    this.images = const [],
  });

  final int seasonNumber;

  final int episodeNumber;

  final SeriesType seriesType;

  final int? absoluteEpisodeNumber;

  final DateTime? airDay;

  final List<MediaImage> images;
}
