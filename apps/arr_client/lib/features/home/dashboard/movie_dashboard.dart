library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../calendar/today.dart';
import '../../statistics/statistics_data.dart';
import '../refresh_home.dart';
import 'dashboard_data.dart';
import 'downloading_block.dart';
import 'missing_block.dart';
import 'missing_shelf_data.dart';
import 'movie_attention_block.dart';
import 'movie_links_block.dart';
import 'movie_stats_block.dart';
import 'movie_upcoming_block.dart';
import 'movie_week_block.dart';
import 'new_for_you_block.dart';

List<Widget> movieDashboard(BuildContext context, String instanceId) => [
  MovieAttentionBlock(instanceId: instanceId),
  MovieUpcomingBlock(instanceId: instanceId),
  DownloadingBlock(instanceId: instanceId, kind: MediaKind.movie),
  MissingBlock(instanceId: instanceId),
  NewForYouBlock(
    instanceId: instanceId,
    kind: MediaKind.movie,
    title: AppLocalizations.of(context).homeRecentlyAdded,
  ),
  MovieWeekBlock(instanceId: instanceId),
  MovieStatsBlock(instanceId: instanceId),
  MovieLinksBlock(instanceId: instanceId),
];

Future<void> refreshMoviePage(
  BuildContext context,
  WidgetRef ref,
  String instanceId,
) {
  final key = weekKeyOf(
    ref.read(todayProvider),
    firstWeekdayIndex(context),
    instanceId,
  );
  final shelf = missingShelfProvider(instanceId);
  return Future.wait([
    refreshHome(ref),
    if (ref.read(shelf.exists)) ref.read(shelf.notifier).reload(),
    ref.read(weekEventsProvider(key).notifier).reload(),
    ref.read(statisticsSeriesProvider(instanceId).notifier).reload(),
  ]);
}
