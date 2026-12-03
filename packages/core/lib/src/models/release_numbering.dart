/// What a release's name parsed to, in the numbers of the episodes it holds.
final class ReleaseNumbering {
  /// Creates a [ReleaseNumbering].
  const ReleaseNumbering({
    required this.absoluteEpisodeNumbers,
    this.seasonNumber,
    this.episodeNumbers = const [],
    this.fullSeason = false,
  });

  /// The numbers across the whole series; what an anime release is named by.
  final List<int> absoluteEpisodeNumbers;

  /// The season it parsed to, where it parsed to one.
  final int? seasonNumber;

  /// The episodes within [seasonNumber]; empty for a whole season.
  final List<int> episodeNumbers;

  /// Whether the release is a whole season.
  final bool fullSeason;
}
