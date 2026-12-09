import 'package:core/core.dart';

import '../l10n/generated/readarr_localizations.dart';

final readarrMonitorOptions = List<MonitorOption>.unmodifiable([
  _option('all', (strings) => strings.monitorAll),
  _option('future', (strings) => strings.monitorFuture),
  _option('missing', (strings) => strings.monitorMissing),
  _option('existing', (strings) => strings.monitorExisting),
  _option('first', (strings) => strings.monitorFirst),
  _option('latest', (strings) => strings.monitorLatest),
  _option('none', (strings) => strings.monitorNone),
]);

final readarrBookMonitorOptions = List<MonitorOption>.unmodifiable([
  _option('specificBook', (strings) => strings.monitorOnlyThisBook),
  _option('all', (strings) => strings.monitorAll),
]);

final readarrListMonitorOptions = List<MonitorOption>.unmodifiable([
  _option('none', (strings) => strings.listMonitorNone),
  _option('specificBook', (strings) => strings.listMonitorListedBook),
  _option('entireAuthor', (strings) => strings.listMonitorEntireAuthor),
]);

final readarrMonitorNewItemsOptions = List<MonitorOption>.unmodifiable([
  _option('all', (strings) => strings.monitorNewItemsAll),
  _option('none', (strings) => strings.monitorNewItemsNone),
  _option('new', (strings) => strings.monitorNewItemsNew),
]);

MonitorOption _option(
  String id,
  String Function(ReadarrLocalizations strings) label,
) => MonitorOption(
  id: id,
  label: (context) => label(ReadarrLocalizations.of(context)),
);
