final class ArtworkException implements Exception {
  const ArtworkException(this.reason, {this.gone = false});

  final String reason;

  final bool gone;

  @override
  String toString() => 'ArtworkException: $reason';
}
