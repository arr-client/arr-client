import 'media_image.dart';

final class Season {
  const Season({
    required this.number,
    required this.monitored,
    this.episodeCount = 0,
    this.episodeFileCount = 0,
    this.totalEpisodeCount = 0,
    this.sizeOnDisk = 0,
    this.images = const [],
  });

  final int number;

  final bool monitored;

  final int episodeCount;

  final int episodeFileCount;

  final int totalEpisodeCount;

  final int sizeOnDisk;

  final List<MediaImage> images;
}
