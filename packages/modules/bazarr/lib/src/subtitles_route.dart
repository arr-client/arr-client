library;

import 'package:core/core.dart';

const subtitlesPattern = 'bazarr/subtitles';

const tabParameter = 'tab';

const providersPattern = '$subtitlesPattern/providers';

const profilesPattern = '$subtitlesPattern/profiles';

const moviePattern = '$subtitlesPattern/movies/:radarrId';

const seriesPattern = '$subtitlesPattern/series/:seriesId';

const episodePattern = '$seriesPattern/episodes/:episodeId';

const movieSearchPattern = '$moviePattern/search';

const episodeSearchPattern = '$episodePattern/search';

String _path(SubtitleMedia media) => switch (media.kind) {
  SubtitleKind.movie => '$subtitlesPattern/movies/${media.radarrId}',
  SubtitleKind.series => '$subtitlesPattern/series/${media.seriesId}',
  SubtitleKind.episode =>
    '$subtitlesPattern/series/${media.seriesId}/episodes/${media.episodeId}',
};

ModuleRoute mediaRoute(String instanceId, SubtitleMedia media) =>
    ModuleRoute(instanceId: instanceId, path: _path(media));

ModuleRoute providersRoute(String instanceId) =>
    ModuleRoute(instanceId: instanceId, path: providersPattern);

ModuleRoute profilesRoute(String instanceId) =>
    ModuleRoute(instanceId: instanceId, path: profilesPattern);

ModuleRoute searchRoute(String instanceId, SubtitleMedia media) =>
    ModuleRoute(instanceId: instanceId, path: '${_path(media)}/search');

String tasksLocation(String instanceId) =>
    Uri(path: '/services/$instanceId/status/tasks').toString();
