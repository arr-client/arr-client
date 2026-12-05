library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../calendar/today.dart';
import '../refresh_home.dart';
import 'dashboard_data.dart';
import 'downloading_block.dart';
import 'links_block.dart';
import 'new_for_you_block.dart';
import 'now_and_next_block.dart';
import 'week_block.dart';

const sonarrServiceType = 'sonarr';

List<Widget> sonarrDashboard(String instanceId) => [
  NowAndNextBlock(instanceId: instanceId),
  DownloadingBlock(instanceId: instanceId),
  NewForYouBlock(instanceId: instanceId),
  WeekBlock(instanceId: instanceId),
  LinksBlock(instanceId: instanceId),
];

Future<void> refreshSonarrPage(
  BuildContext context,
  WidgetRef ref,
  String instanceId,
) {
  final key = weekKeyOf(
    ref.read(todayProvider),
    MaterialLocalizations.of(context).firstDayOfWeekIndex,
    instanceId,
  );
  return Future.wait([
    refreshHome(ref),
    ref.read(weekEventsProvider(key).notifier).reload(),
  ]);
}
