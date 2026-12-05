import 'language.dart';
import 'quality.dart';

final class MediaFile {
  const MediaFile({
    required this.id,
    required this.path,
    required this.size,
    this.quality,
    this.video,
    this.audio,
    this.languages = const [],
    this.addedAt,
  });

  final int id;

  final String path;

  final int size;

  final Quality? quality;

  final List<Language> languages;

  final String? video;

  final String? audio;

  final DateTime? addedAt;
}
