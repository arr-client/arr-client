import 'subtitle_language.dart';
import 'subtitle_media.dart';

final class SubtitleBlacklistEntry {
  const SubtitleBlacklistEntry({
    required this.whenText,
    required this.mediaRef,
    required this.title,
    required this.language,
    this.provider,
    this.subsId,
  });

  final String whenText;

  final SubtitleMedia mediaRef;

  final String title;

  final SubtitleLanguage language;

  final String? provider;

  final String? subsId;
}
