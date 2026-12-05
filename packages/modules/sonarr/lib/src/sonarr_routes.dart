library;

import 'package:core/core.dart';

const seriesPath = 'sonarr/series/:seriesId';

const seasonPath = 'sonarr/series/:seriesId/seasons/:season';

const episodePath = 'sonarr/episodes/:episodeId';

const filesPath = 'sonarr/series/:seriesId/files';

const seasonFilesPath = 'sonarr/series/:seriesId/seasons/:season/files';

ModuleRoute filesRoute(ItemRef series, {int? season}) => ModuleRoute(
  instanceId: series.instanceId,
  path: season == null
      ? 'sonarr/series/${series.remoteId}/files'
      : 'sonarr/series/${series.remoteId}/seasons/$season/files',
);

ModuleRoute itemRoute(ItemRef ref) => switch (ref.kind) {
  MediaKind.series => ModuleRoute(
    instanceId: ref.instanceId,
    path: 'sonarr/series/${ref.remoteId}',
  ),
  MediaKind.episode => ModuleRoute(
    instanceId: ref.instanceId,
    path: 'sonarr/episodes/${ref.remoteId}',
  ),
  _ => throw ArgumentError.value(ref.kind, 'kind', 'no screen of Sonarr'),
};

ModuleRoute seasonRoute(ItemRef series, int number) => ModuleRoute(
  instanceId: series.instanceId,
  path: 'sonarr/series/${series.remoteId}/seasons/$number',
);
