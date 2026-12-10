final class SubtitleCompanions {
  const SubtitleCompanions({this.seriesVersion, this.movieVersion});

  final String? seriesVersion;

  final String? movieVersion;
}

final class SubtitleSummary {
  const SubtitleSummary({
    this.wantedMovies,
    this.wantedEpisodes,
    this.companions,
  });

  final int? wantedMovies;

  final int? wantedEpisodes;

  final SubtitleCompanions? companions;
}
