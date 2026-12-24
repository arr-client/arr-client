final class BookSeriesEntry {
  const BookSeriesEntry({
    required this.bookId,
    required this.order,
    this.position,
  });

  final int bookId;

  final int order;

  final String? position;
}

final class BookSeries {
  const BookSeries({
    required this.id,
    required this.title,
    required this.entries,
  });

  final int id;

  final String title;

  final List<BookSeriesEntry> entries;
}
