import 'package:core/core.dart';

import '../adapters/album_editor.dart';
import '../adapters/files.dart';

final class LidarrSources {
  LidarrSources({
    required this.instanceId,
    required this.library,
    required this.history,
    required this.commands,
    required this.editor,
    required this.files,
    required this.artwork,
    required this.navigator,
    this.removals = const Stream.empty(),
    this.albumsLayout,
  });

  final String instanceId;

  final LibraryProvider library;

  final HistoryProvider history;

  final CommandProvider commands;

  final LidarrAlbumEditor editor;
  final LidarrFiles files;

  final ArtworkLoader artwork;

  final AppNavigator navigator;

  final Stream<ItemRef> removals;

  final AlbumsLayoutScope? albumsLayout;

  ItemRef artist(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.artist, remoteId: id);

  ItemRef album(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.album, remoteId: id);
}
