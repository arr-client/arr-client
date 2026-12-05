import 'package:core/core.dart';

final class LidarrSources {
  LidarrSources({
    required this.instanceId,
    required this.library,
    required this.history,
    required this.commands,
    required this.artwork,
    required this.navigator,
    this.removals = const Stream.empty(),
  });

  final String instanceId;

  final LibraryProvider library;

  final HistoryProvider history;

  final CommandProvider commands;

  final ArtworkLoader artwork;

  final AppNavigator navigator;

  final Stream<ItemRef> removals;

  ItemRef artist(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.artist, remoteId: id);

  ItemRef album(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.album, remoteId: id);
}
