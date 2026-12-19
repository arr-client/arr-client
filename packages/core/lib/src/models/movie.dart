part of 'library_item.dart';

final class Movie extends LibraryItem {
  const Movie({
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
    this.runtime,
    this.certification,
    this.studio,
    this.inCinemas,
    this.digitalRelease,
    this.physicalRelease,
    this.file,
    this.genres = const [],
    this.ratings = const [],
    this.minimumAvailability = MinimumAvailability.unknown,
    this.status = MovieStatus.unknown,
    this.originalLanguage,
    this.collection,
    this.collectionTmdbId,
    this.ids = const MovieIds(),
    this.alternateTitles = const [],
    this.hasFile = false,
    this.available,
    this.lastSearchTime,
    this.qualityCutoff,
    this.fileQuality,
  });

  final Duration? runtime;

  final List<String> genres;

  final String? certification;

  final List<Rating> ratings;

  final String? studio;

  final DateTime? inCinemas;

  final DateTime? digitalRelease;

  final DateTime? physicalRelease;

  final MinimumAvailability minimumAvailability;

  final MediaFile? file;

  final MovieStatus status;

  final String? originalLanguage;

  final String? collection;

  final int? collectionTmdbId;

  final MovieIds ids;

  final List<AlternateTitle> alternateTitles;

  final bool hasFile;

  final bool? available;

  final DateTime? lastSearchTime;

  final String? qualityCutoff;

  final String? fileQuality;

  bool get belowCutoff =>
      monitored && hasFile && (file?.qualityCutoffNotMet ?? false);

  bool get awaitsSearch => state == ItemState.missing || belowCutoff;

  @override
  List<String> get searchTitles => [
    title,
    for (final alternate in alternateTitles) alternate.title,
  ];

  @override
  List<String> get searchIds => [
    if (ids.tmdb != null) '${ids.tmdb}',
    ?ids.imdb,
  ];
}
