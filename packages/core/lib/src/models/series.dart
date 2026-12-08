part of 'library_item.dart';

final class Series extends LibraryItem {
  const Series({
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
    this.network,
    this.runtime,
    this.certification,
    this.seriesType = SeriesType.unknown,
    this.seasonFolder = false,
    this.monitorNewItems = MonitorNewItems.unknown,
    this.status = SeriesStatus.unknown,
    this.genres = const [],
    this.ratings = const [],
    this.seasons = const [],
    this.firstAired,
    this.lastAired,
    this.nextAiring,
    this.previousAiring,
    this.originalLanguage,
    this.episodeFileCount = 0,
    this.ids = const SeriesIds(),
    this.alternateTitles = const [],
    this.seasonCount,
    this.releaseGroups = const [],
    this.episodeCount = 0,
    this.totalEpisodeCount = 0,
  });

  final SeriesType seriesType;

  final bool seasonFolder;

  final MonitorNewItems monitorNewItems;

  final String? network;

  final SeriesStatus status;

  final Duration? runtime;

  final List<String> genres;

  final String? certification;

  final List<Rating> ratings;

  final List<Season> seasons;

  final DateTime? firstAired;

  final DateTime? lastAired;

  final DateTime? nextAiring;

  final DateTime? previousAiring;

  final String? originalLanguage;

  final int episodeFileCount;

  final SeriesIds ids;

  final List<AlternateTitle> alternateTitles;

  final int? seasonCount;

  final List<String> releaseGroups;

  final int episodeCount;

  final int totalEpisodeCount;

  @override
  List<String> get searchTitles => [
    title,
    for (final alternate in alternateTitles) alternate.title,
  ];

  @override
  List<String> get searchIds => [
    if (ids.tvdb != null) '${ids.tvdb}',
    if (ids.tmdb != null) '${ids.tmdb}',
    ?ids.imdb,
  ];
}
