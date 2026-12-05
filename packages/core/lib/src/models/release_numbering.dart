final class ReleaseNumbering {
  const ReleaseNumbering({
    required this.absoluteEpisodeNumbers,
    this.seasonNumber,
    this.episodeNumbers = const [],
    this.fullSeason = false,
  });

  final List<int> absoluteEpisodeNumbers;

  final int? seasonNumber;

  final List<int> episodeNumbers;

  final bool fullSeason;
}
