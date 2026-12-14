import 'package:core/core.dart';

import '../l10n/generated/lidarr_localizations.dart';

final lidarrMonitorOptions = List<MonitorOption>.unmodifiable([
  _option('all', (strings) => strings.monitorAll, alsoMonitorsItem: true),
  _option('future', (strings) => strings.monitorFuture, alsoMonitorsItem: true),
  _option(
    'missing',
    (strings) => strings.monitorMissing,
    alsoMonitorsItem: true,
  ),
  _option(
    'existing',
    (strings) => strings.monitorExisting,
    alsoMonitorsItem: true,
  ),
  _option('first', (strings) => strings.monitorFirst, alsoMonitorsItem: true),
  _option('latest', (strings) => strings.monitorLatest, alsoMonitorsItem: true),
  _option('none', (strings) => strings.monitorNone),
]);

final lidarrMonitorNewItemsOptions = List<MonitorOption>.unmodifiable([
  _option('all', (strings) => strings.monitorNewItemsAll),
  _option('none', (strings) => strings.monitorNewItemsNone),
  _option('new', (strings) => strings.monitorNewItemsNew),
]);

final lidarrListMonitorOptions = List<MonitorOption>.unmodifiable([
  _option('none', (strings) => strings.listMonitorNone),
  _option('specificAlbum', (strings) => strings.listMonitorSpecificAlbum),
  _option('entireArtist', (strings) => strings.listMonitorEntireArtist),
]);

MonitorOption _option(
  String id,
  String Function(LidarrLocalizations strings) label, {
  bool alsoMonitorsItem = false,
}) => MonitorOption(
  id: id,
  label: (context) => label(LidarrLocalizations.of(context)),
  alsoMonitorsItem: alsoMonitorsItem,
);
