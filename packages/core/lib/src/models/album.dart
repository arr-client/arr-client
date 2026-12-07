part of 'library_item.dart';

final class Album extends LibraryItem {
  const Album({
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
    this.albumType,
    this.releaseDate,
    this.lastSearchTime,
    this.tracks = const [],
  });

  final String? albumType;

  final DateTime? releaseDate;

  final DateTime? lastSearchTime;

  final List<Track> tracks;
}
