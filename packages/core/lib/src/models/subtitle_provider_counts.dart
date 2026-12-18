final class SubtitleProviderCounts {
  const SubtitleProviderCounts({
    required this.active,
    required this.throttled,
    required this.failing,
    this.unknown = 0,
  });

  final int active;

  final int throttled;

  final int failing;

  final int unknown;

  int get total => active + throttled + failing + unknown;

  bool get hasTrouble => throttled > 0 || failing > 0;
}
