import 'subtitle_language.dart';
import 'subtitle_media.dart';

final class SubtitleWant {
  const SubtitleWant({
    required this.media,
    required this.title,
    required this.missing,
    this.seriesTitle,
  });

  final String? seriesTitle;

  final SubtitleMedia media;

  final String title;

  final List<SubtitleLanguage> missing;
}
