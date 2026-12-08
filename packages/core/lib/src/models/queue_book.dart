import 'media_image.dart';

final class QueueBook {
  const QueueBook({required this.title, this.author, this.images = const []});

  final String title;

  final String? author;

  final List<MediaImage> images;

  String get label => author == null ? title : '$author - $title';
}
