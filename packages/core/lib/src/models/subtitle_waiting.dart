import 'media_image.dart';
import 'subtitle_language.dart';
import 'subtitle_media.dart';

final class SubtitleWaiting {
  const SubtitleWaiting({
    required this.media,
    required this.title,
    required this.count,
    required this.languages,
    this.poster,
    this.atLeast = false,
  });

  final SubtitleMedia media;

  final String title;

  final int count;

  final bool atLeast;

  final List<SubtitleLanguage> languages;

  final MediaImage? poster;
}
