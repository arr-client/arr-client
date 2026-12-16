final class ArtworkException implements Exception {
  const ArtworkException(
    this.reason, {
    this.gone = false,
    this.refused = false,
  });

  final String reason;

  final bool gone;

  final bool refused;

  @override
  String toString() => 'ArtworkException: $reason';
}
