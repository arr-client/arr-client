final class AlbumEdition {
  const AlbumEdition({
    required this.id,
    required this.title,
    required this.monitored,
    this.disambiguation,
    this.format,
    this.status,
    this.countries = const [],
    this.labels = const [],
    this.trackCount = 0,
    this.duration,
  });

  final int id;

  final String title;

  final bool monitored;

  final String? disambiguation;

  final String? format;

  final String? status;

  final List<String> countries;

  final List<String> labels;

  final int trackCount;

  final Duration? duration;
}
