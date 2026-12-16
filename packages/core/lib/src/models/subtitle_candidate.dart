import 'subtitle_language.dart';

final class SubtitleCandidate {
  const SubtitleCandidate({
    required this.provider,
    required this.language,
    required this.score,
    required this.originalFormat,
    required this.token,
    this.matches = const [],
    this.dontMatches = const [],
    this.releases = const [],
    this.uploader,
  });

  final String provider;

  final SubtitleLanguage language;

  final double score;

  final List<String> matches;

  final List<String> dontMatches;

  final List<String> releases;

  final String? uploader;

  final String originalFormat;

  final String token;
}
