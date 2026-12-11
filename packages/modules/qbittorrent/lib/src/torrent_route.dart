library;

import 'package:core/core.dart';

const torrentPattern = 'qbittorrent/torrent';

const torrentHashParameter = 'hash';

ModuleRoute torrentRoute(String instanceId, String hash) => ModuleRoute(
  instanceId: instanceId,
  path: torrentPattern,
  query: {torrentHashParameter: hash},
);
