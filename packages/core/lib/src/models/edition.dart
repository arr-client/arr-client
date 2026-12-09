final class Edition {
  const Edition({
    required this.title,
    required this.monitored,
    this.id,
    this.foreignId,
    this.format,
    this.language,
    this.publisher,
    this.isbn,
    this.asin,
    this.disambiguation,
    this.pageCount,
    this.releaseDate,
  });

  final int? id;

  final String? foreignId;

  final String title;

  final String? format;

  final String? language;

  final String? publisher;

  final String? isbn;

  final String? asin;

  final String? disambiguation;

  final int? pageCount;

  final DateTime? releaseDate;

  final bool monitored;
}
