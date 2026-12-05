library;

import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:lidarr/lidarr_module.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:qbittorrent/qbittorrent_module.dart';
import 'package:radarr/radarr_module.dart';
import 'package:readarr/readarr_module.dart';
import 'package:seerr/seerr_module.dart';
import 'package:sonarr/sonarr_module.dart';

List<ServiceModule> serviceModules() => [
  RadarrModule(),
  SonarrModule(),
  LidarrModule(),
  ReadarrModule(),
  QbittorrentModule(),
  ProwlarrModule(),
  BazarrModule(),
  SeerrModule(),
];

const List<LocalizationsDelegate<Object?>> moduleLocalizationsDelegates = [
  RadarrLocalizations.delegate,
  SonarrLocalizations.delegate,
  LidarrLocalizations.delegate,
  ReadarrLocalizations.delegate,
  QbittorrentLocalizations.delegate,
  ProwlarrLocalizations.delegate,
  BazarrLocalizations.delegate,
  SeerrLocalizations.delegate,
];
