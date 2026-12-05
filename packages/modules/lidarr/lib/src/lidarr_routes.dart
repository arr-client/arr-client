library;

import 'package:core/core.dart';

const artistPath = 'lidarr/artists/:artistId';

const albumPath = 'lidarr/albums/:albumId';

ModuleRoute itemRoute(ItemRef ref) => switch (ref.kind) {
  MediaKind.artist => ModuleRoute(
    instanceId: ref.instanceId,
    path: 'lidarr/artists/${ref.remoteId}',
  ),
  MediaKind.album => ModuleRoute(
    instanceId: ref.instanceId,
    path: 'lidarr/albums/${ref.remoteId}',
  ),
  _ => throw ArgumentError.value(ref.kind, 'kind', 'no screen of Lidarr'),
};
