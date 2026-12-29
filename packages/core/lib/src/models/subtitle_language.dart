final class SubtitleLanguage {
  const SubtitleLanguage({
    required this.code,
    this.forced = false,
    this.hi = false,
    this.name,
  });

  final String code;

  final String? name;

  final bool forced;

  final bool hi;
}
