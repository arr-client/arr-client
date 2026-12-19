part of 'library_item.dart';

final class Episode extends LibraryItem {
  const Episode({
    required super.ref,
    required super.title,
    required super.sortTitle,
    required super.monitored,
    required super.state,
    required this.seasonNumber,
    required this.episodeNumber,
    required this.hasFile,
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
    this.airDateUtc,
    this.airDay,
    this.absoluteEpisodeNumber,
    this.seriesType = SeriesType.standard,
    this.file,
    this.lastSearchTime,
    this.qualityCutoff,
    this.runtime,
    this.grabbed = false,
    this.markers = const {},
    this.sceneSeasonNumber,
    this.sceneEpisodeNumber,
    this.usesSceneNumbering = false,
    this.queueProgress,
    this.network,
  });

  final int seasonNumber;

  final int episodeNumber;

  final DateTime? airDateUtc;

  final DateTime? airDay;

  final int? absoluteEpisodeNumber;

  final SeriesType seriesType;

  final bool hasFile;

  final MediaFile? file;

  final DateTime? lastSearchTime;

  final String? qualityCutoff;

  final Duration? runtime;

  final bool grabbed;

  final Set<CalendarMarker> markers;

  final int? sceneSeasonNumber;

  final int? sceneEpisodeNumber;

  final bool usesSceneNumbering;

  final double? queueProgress;

  final String? network;

  bool get belowCutoff =>
      monitored && hasFile && (file?.qualityCutoffNotMet ?? false);

  bool get awaitsSearch => state == ItemState.missing || belowCutoff;
}
