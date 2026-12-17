library;

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'downloading_block.dart';
import 'missing_block.dart';
import 'movie_attention_block.dart';
import 'movie_links_block.dart';
import 'movie_upcoming_block.dart';
import 'movie_week_block.dart';
import 'music_stats_block.dart';
import 'new_for_you_block.dart';

List<Widget> musicDashboard(BuildContext context, String instanceId) => [
  MovieAttentionBlock(instanceId: instanceId),
  MovieUpcomingBlock(instanceId: instanceId, kind: MediaKind.album),
  DownloadingBlock(instanceId: instanceId, kind: MediaKind.album),
  MissingBlock(instanceId: instanceId),
  NewForYouBlock(
    instanceId: instanceId,
    kind: MediaKind.album,
    title: AppLocalizations.of(context).homeRecentlyAdded,
  ),
  MovieWeekBlock(instanceId: instanceId),
  MusicStatsBlock(instanceId: instanceId),
  MovieLinksBlock(instanceId: instanceId, kind: MediaKind.album),
];
