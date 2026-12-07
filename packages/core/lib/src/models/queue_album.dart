import 'media_image.dart';

final class QueueAlbum {
  const QueueAlbum({required this.title, this.artist, this.images = const []});

  final String title;

  final String? artist;

  final List<MediaImage> images;

  String get label => artist == null ? title : '$artist - $title';
}
