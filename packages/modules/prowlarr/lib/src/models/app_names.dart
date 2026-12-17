library;

const knownAppNames = <String>[
  'Sonarr',
  'Radarr',
  'Lidarr',
  'Readarr',
  'Whisparr',
  'Prowlarr',
  'Bazarr',
  'Overseerr',
  'Jellyseerr',
  'Seerr',
  'Mylar',
  'qBittorrent',
  'Jellyfin',
  'Plex',
  'Emby',
  'Tautulli',
  'LunaSea',
  'nzb360',
  'Mozilla',
  'Other',
];

final _knownApps = {for (final name in knownAppNames) name.toLowerCase(): name};

final _whitespace = RegExp(r'\s+');

String? indexerAppName(String? agent) {
  final text = (agent ?? '').replaceAll(_whitespace, ' ').trim();
  final slash = text.indexOf('/');
  final name = (slash < 0 ? text : text.substring(0, slash)).trim();
  return _knownApps[name.toLowerCase()];
}
