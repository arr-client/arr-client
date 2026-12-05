final class AlternateTitle {
  const AlternateTitle({
    required this.title,
    this.seasonNumber,
    this.sceneSeasonNumber,
    this.sceneOrigin,
  });

  final String title;

  final int? seasonNumber;

  final int? sceneSeasonNumber;

  final String? sceneOrigin;
}
