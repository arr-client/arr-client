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
    this.genres = const [],
    this.ratings = const [],
    this.parentSortTitle,
    this.hasFile = false,
    this.bookCount = 0,
    this.lastSearchTime,
    this.pageCount,
    this.disambiguation,
    this.links = const [],
  });

  final String? seriesTitle;

  final List<Edition> editions;

  final bool switchesEditions;

  final List<MediaFile> files;

  final DateTime? releaseDate;

  final List<String> genres;

  final List<Rating> ratings;

  final String? parentSortTitle;

  final bool hasFile;

  final int bookCount;

  final DateTime? lastSearchTime;

  final int? pageCount;

  final String? disambiguation;

  final List<ArtistLink> links;

  @override
  List<String> get searchTitles => [title, ?parentTitle, ?seriesTitle];
}
