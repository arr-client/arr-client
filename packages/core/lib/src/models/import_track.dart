/// A track a file of a manual import can be matched to.
final class ImportTrack {
  /// Creates an [ImportTrack].
  const ImportTrack({
    required this.id,
    required this.title,
    required this.number,
    required this.discNumber,
    required this.hasFile,
  });

  /// The server's id.
  final int id;

  /// The title.
  final String title;

  /// Number as printed, which need not be numeric.
  final String number;

  /// Disc.
  final int discNumber;

  /// Whether the server has a file for it, which an import would delete.
  final bool hasFile;
}
