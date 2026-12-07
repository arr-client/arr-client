part of 'library_item.dart';

final class Artist extends LibraryItem {
  const Artist({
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
    this.albums = const [],
    this.status = SeriesStatus.unknown,
    this.artistType,
    this.genres = const [],
    this.albumCount = 0,
    this.trackFileCount = 0,
    this.trackCount = 0,
    this.totalTrackCount = 0,
    this.nextAlbum,
    this.lastAlbum,
    this.nextAlbumTitle,
    this.lastAlbumTitle,
    this.links = const [],
    this.ratings = const [],
    this.monitorNewItems = MonitorNewItems.unknown,
  });

  final int? metadataProfileId;

  final MonitorNewItems monitorNewItems;

  final List<Album> albums;

  final SeriesStatus status;

  final String? artistType;

  final List<String> genres;

  final int albumCount;

  final int trackFileCount;

  final int trackCount;

  final int totalTrackCount;

  final DateTime? nextAlbum;

  final DateTime? lastAlbum;

  final String? nextAlbumTitle;

  final String? lastAlbumTitle;

  final List<ArtistLink> links;

  final List<Rating> ratings;
}
