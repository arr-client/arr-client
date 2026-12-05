final class ExternalIds {
  const ExternalIds({
    this.tmdbId,
    this.tvdbId,
    this.imdbId,
    this.musicBrainzId,
    this.foreignId,
  });

  final int? tmdbId;

  final int? tvdbId;

  final String? imdbId;

  final String? musicBrainzId;

  final String? foreignId;
}
