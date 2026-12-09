part of 'library_item.dart';

final class Book extends LibraryItem {
  const Book({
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
    this.seriesTitle,
    this.editions = const [],
    this.switchesEditions = false,
    this.files = const [],
    this.releaseDate,
    this.lastSearchTime,
  });

  final String? seriesTitle;

  final List<Edition> editions;

  final bool switchesEditions;

  final List<MediaFile> files;

  final DateTime? releaseDate;

  final DateTime? lastSearchTime;
}
