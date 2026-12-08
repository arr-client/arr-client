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
    this.secondaryTypes = const [],
    this.trackFileCount = 0,
    this.trackCount = 0,
    this.totalTrackCount = 0,
    this.disambiguation,
    this.genres = const [],
    this.ratings = const [],
    this.links = const [],
    this.duration,
    this.editions = const [],
    this.switchesEditions = false,
  });

  final String? albumType;

  final DateTime? releaseDate;

  final DateTime? lastSearchTime;

  final List<Track> tracks;

  final List<String> secondaryTypes;

  final int trackFileCount;

  final int trackCount;

  final int totalTrackCount;

  final String? disambiguation;

  final List<String> genres;

  final List<Rating> ratings;

  final List<ArtistLink> links;

  final Duration? duration;

  final List<AlbumEdition> editions;

  final bool switchesEditions;
}
