final class SubtitleCompanions {
  const SubtitleCompanions({this.sonarrVersion, this.radarrVersion});

  final String? sonarrVersion;

  final String? radarrVersion;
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
