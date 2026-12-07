import 'media_image.dart';

final class QueueMovie {
  const QueueMovie({required this.title, this.year, this.images = const []});

  final String title;

  final int? year;

  final List<MediaImage> images;

  String get label => year == null ? title : '$title ($year)';
}
