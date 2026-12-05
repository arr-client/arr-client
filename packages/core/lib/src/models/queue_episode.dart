import 'media_image.dart';
import 'series_type.dart';

/// The episode a queue entry is for, as far as its numbering goes.
final class QueueEpisode {
  /// Creates a [QueueEpisode].
  const QueueEpisode({
    required this.seasonNumber,
    required this.episodeNumber,
    this.seriesType = SeriesType.standard,
    this.absoluteEpisodeNumber,
    this.airDay,
    this.images = const [],
  });

  /// The season; 0 holds specials.
  final int seasonNumber;

  /// The number within the season.
  final int episodeNumber;

  /// How its series numbers episodes.
  final SeriesType seriesType;

  /// The number across the whole series, where the server gives one.
  final int? absoluteEpisodeNumber;

  /// The day it aired where the network is; only the date is meaningful.
  final DateTime? airDay;

  final List<MediaImage> images;
}
