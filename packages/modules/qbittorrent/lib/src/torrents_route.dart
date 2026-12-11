library;

import 'package:core/core.dart';

const torrentsPattern = 'qbittorrent/torrents';

ModuleRoute torrentsRoute(String instanceId) =>
    ModuleRoute(instanceId: instanceId, path: torrentsPattern);
