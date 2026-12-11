final class ImportTrack {
  const ImportTrack({
    required this.id,
    required this.title,
    required this.number,
    required this.discNumber,
    required this.hasFile,
    this.fileId,
  });

  final int id;

  final String title;

  final String number;

  final int discNumber;

  final bool hasFile;

  final int? fileId;
}
