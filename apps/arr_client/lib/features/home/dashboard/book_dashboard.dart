library;

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import 'book_rails.dart';
import 'book_stats_block.dart';
import 'downloading_block.dart';
import 'missing_block.dart';
import 'movie_links_block.dart';
import 'movie_week_block.dart';

List<Widget> bookDashboard(BuildContext context, String instanceId) => [
  BookRecentRail(instanceId: instanceId),
  BookComingSoonRail(instanceId: instanceId),
  DownloadingBlock(instanceId: instanceId, kind: MediaKind.book),
  MissingBlock(instanceId: instanceId),
  MovieWeekBlock(instanceId: instanceId),
  BookStatsBlock(instanceId: instanceId),
  MovieLinksBlock(instanceId: instanceId, kind: MediaKind.book),
];
