import 'monitor_option.dart';
import 'series_type.dart';

enum ImportListKind {
  program,
  plex,
  trakt,
  simkl,
  tmdb,
  lastFm,
  spotify,
  goodreads,
  hardcover,
  other,
  advanced,
  unknown,
}

final class ImportList {
  const ImportList({
    required this.id,
    required this.name,
    required this.kind,
    required this.addsAutomatically,
    required this.searchesForMissing,
    this.seasonFolders,
    this.seriesType,
    this.implementation,
    this.monitor,
    this.rootFolder,
    this.enabled = true,
    this.qualityProfile,
    this.metadataProfile,
  });

  final int id;

  final String name;

  final String? implementation;

  final ImportListKind kind;

  final bool enabled;

  final bool addsAutomatically;

  final bool searchesForMissing;

  final bool? seasonFolders;

  final SeriesType? seriesType;

  final MonitorOption? monitor;

  final String? rootFolder;

  final String? qualityProfile;

  final String? metadataProfile;
}
