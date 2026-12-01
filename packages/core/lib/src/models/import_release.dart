import 'import_track.dart';

/// The release of an album that the server chose for a file of a manual
/// import. An import makes it the one the album is monitored for.
final class ImportRelease {
  /// Creates an [ImportRelease].
  const ImportRelease({
    required this.title,
    required this.format,
    required this.disambiguation,
    required this.trackCount,
    required this.monitored,
    required this.tracks,
  });

  /// The release's title, which need not be the album's; empty if none.
  final String title;

  /// Its media, such as CD; empty if none.
  final String format;

  /// What the server says tells it from others; empty if nothing.
  final String disambiguation;

  /// How many tracks it has; 0 if not known.
  final int trackCount;

  /// Whether the album is monitored for it now.
  final bool monitored;

  /// Its tracks, in their order on it.
  final List<ImportTrack> tracks;
}
