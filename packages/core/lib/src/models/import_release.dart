import 'import_track.dart';

final class ImportRelease {
  const ImportRelease({
    required this.title,
    required this.format,
    required this.disambiguation,
    required this.trackCount,
    required this.monitored,
    required this.tracks,
  });

  final String title;

  final String format;

  final String disambiguation;

  final int trackCount;

  final bool monitored;

  final List<ImportTrack> tracks;
}
