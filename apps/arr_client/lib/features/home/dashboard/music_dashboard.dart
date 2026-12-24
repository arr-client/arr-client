library;

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import 'downloading_block.dart';
import 'missing_block.dart';
import 'movie_links_block.dart';
import 'movie_week_block.dart';
import 'music_rails.dart';
import 'music_stats_block.dart';

List<Widget> musicDashboard(BuildContext context, String instanceId) => [
  MusicNewRail(instanceId: instanceId),
  MusicComingRail(instanceId: instanceId),
  DownloadingBlock(instanceId: instanceId, kind: MediaKind.album, quiet: true),
  MissingBlock(instanceId: instanceId),
  MovieWeekBlock(instanceId: instanceId),
  MusicStatsBlock(instanceId: instanceId),
  MovieLinksBlock(instanceId: instanceId, kind: MediaKind.album),
];
