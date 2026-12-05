final class SubtitleLanguage {
  const SubtitleLanguage({
    required this.code,
    this.forced = false,
    this.hi = false,
  });

  final String code;

  final bool forced;

  final bool hi;
}
