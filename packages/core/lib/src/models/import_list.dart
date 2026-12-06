import 'monitor_option.dart';
import 'series_type.dart';

enum ImportListKind { program, plex, trakt, simkl, other, advanced, unknown }

final class ImportList {
  const ImportList({
    required this.id,
    required this.name,
    required this.kind,
    required this.addsAutomatically,
    required this.searchesForMissing,
    required this.seasonFolders,
    required this.seriesType,
    this.implementation,
    this.monitor,
    this.rootFolder,
  });

  final int id;

  final String name;

  final String? implementation;

  final ImportListKind kind;

  final bool addsAutomatically;

  final bool searchesForMissing;

  final bool seasonFolders;

  final SeriesType seriesType;

  final MonitorOption? monitor;

  final String? rootFolder;
}
