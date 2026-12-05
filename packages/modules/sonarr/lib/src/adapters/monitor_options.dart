import 'package:core/core.dart';

import '../l10n/generated/sonarr_localizations.dart';

final sonarrMonitorOptions = List<MonitorOption>.unmodifiable([
  _option(
    'all',
    (strings) => strings.monitorAll,
    (strings) => strings.monitorAllDescription,
  ),
  _option(
    'future',
    (strings) => strings.monitorFuture,
    (strings) => strings.monitorFutureDescription,
  ),
  _option(
    'missing',
    (strings) => strings.monitorMissing,
    (strings) => strings.monitorMissingDescription,
  ),
  _option(
    'existing',
    (strings) => strings.monitorExisting,
    (strings) => strings.monitorExistingDescription,
  ),
  _option(
    'recent',
    (strings) => strings.monitorRecent,
    (strings) => strings.monitorRecentDescription,
  ),
  _option(
    'pilot',
    (strings) => strings.monitorPilot,
    (strings) => strings.monitorPilotDescription,
  ),
  _option(
    'firstSeason',
    (strings) => strings.monitorFirstSeason,
    (strings) => strings.monitorFirstSeasonDescription,
  ),
  _option(
    'lastSeason',
    (strings) => strings.monitorLastSeason,
    (strings) => strings.monitorLastSeasonDescription,
  ),
  _option(
    'monitorSpecials',
    (strings) => strings.monitorSpecials,
    (strings) => strings.monitorSpecialsDescription,
  ),
  _option(
    'unmonitorSpecials',
    (strings) => strings.unmonitorSpecials,
    (strings) => strings.unmonitorSpecialsDescription,
  ),
  _option(
    'none',
    (strings) => strings.monitorNone,
    (strings) => strings.monitorNoneDescription,
  ),
]);

final sonarrMonitorNewItemsOptions = List<MonitorOption>.unmodifiable([
  _option(
    'all',
    (strings) => strings.monitorNewItemsAll,
    (strings) => strings.monitorNewItemsAllDescription,
  ),
  _option(
    'none',
    (strings) => strings.monitorNewItemsNone,
    (strings) => strings.monitorNewItemsNoneDescription,
  ),
]);

MonitorOption _option(
  String id,
  String Function(SonarrLocalizations strings) label,
  String Function(SonarrLocalizations strings) description,
) => MonitorOption(
  id: id,
  label: (context) => label(SonarrLocalizations.of(context)),
  description: (context) => description(SonarrLocalizations.of(context)),
);
