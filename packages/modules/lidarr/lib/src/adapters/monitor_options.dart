import 'package:core/core.dart';

import '../l10n/generated/lidarr_localizations.dart';

final lidarrMonitorOptions = List<MonitorOption>.unmodifiable([
  _option('all', (strings) => strings.monitorAll),
  _option('future', (strings) => strings.monitorFuture),
  _option('missing', (strings) => strings.monitorMissing),
  _option('existing', (strings) => strings.monitorExisting),
  _option('first', (strings) => strings.monitorFirst),
  _option('latest', (strings) => strings.monitorLatest),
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
  String Function(LidarrLocalizations strings) label,
) => MonitorOption(
  id: id,
  label: (context) => label(LidarrLocalizations.of(context)),
);
