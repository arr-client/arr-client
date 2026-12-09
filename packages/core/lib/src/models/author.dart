part of 'library_item.dart';

final class Author extends LibraryItem {
  const Author({
    required super.ref,
    required super.title,
    required super.sortTitle,
    required super.monitored,
    required super.state,
    super.year,
    super.overview,
    super.images,
    super.qualityProfileId,
    super.tagIds,
    super.path,
    super.sizeOnDisk,
    super.addedAt,
    super.parent,
    super.parentTitle,
    this.metadataProfileId,
    this.monitorNewItems = MonitorNewItems.unknown,
    this.books = const [],
    this.bookCount = 0,
    this.availableBookCount = 0,
    this.totalBookCount = 0,
    this.status = SeriesStatus.unknown,
    this.genres = const [],
    this.ratings = const [],
    this.bookFileCount = 0,
    this.nextBook,
    this.lastBook,
    this.sortNameLastFirst,
    this.links = const [],
  });

  final int? metadataProfileId;

  final MonitorNewItems monitorNewItems;

  final List<Book> books;

  final int bookCount;

  final int availableBookCount;

  final int totalBookCount;

  final SeriesStatus status;

  final List<String> genres;

  final List<Rating> ratings;

  final int bookFileCount;

  final DateTime? nextBook;

  final DateTime? lastBook;

  final String? sortNameLastFirst;

  final List<ArtistLink> links;
}
