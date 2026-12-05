import 'subtitle_language.dart';
import 'subtitle_media.dart';

final class SubtitleHistoryEvent {
  const SubtitleHistoryEvent({
    required this.whenText,
    required this.mediaRef,
    required this.title,
    required this.language,
    required this.action,
    this.provider,
    this.score,
  });

  final String whenText;

  final SubtitleMedia mediaRef;

  final String title;

  final SubtitleLanguage language;

  final String? provider;

  final String action;

  final String? score;
}
