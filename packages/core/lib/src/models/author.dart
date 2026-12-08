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
  });

  final int? metadataProfileId;

  final MonitorNewItems monitorNewItems;

  final List<Book> books;
}
