import 'package:core/core.dart';

import '../adapters/files.dart';

final class SonarrSources {
  SonarrSources({
    required this.instanceId,
    required this.library,
    required this.history,
    required this.commands,
    required this.files,
    required this.artwork,
    required this.navigator,
    this.version,
    this.removals = const Stream.empty(),
    this.seen,
    this.episodeColumns,
  });

  final String instanceId;

  final LibraryProvider library;

  final HistoryProvider history;

  final CommandProvider commands;

  final SonarrFiles files;

  final ArtworkLoader artwork;

  final AppNavigator navigator;

  final String? version;

  bool get reportsLastSearch => versionAtLeast(version, 5);

  final Stream<ItemRef> removals;

  final SeenScope? seen;

  final EpisodeColumnsScope? episodeColumns;

  ItemRef series(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.series, remoteId: id);

  ItemRef episode(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.episode, remoteId: id);
}
