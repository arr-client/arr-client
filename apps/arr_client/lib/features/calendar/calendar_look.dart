library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../library/state_appearance.dart';

extension CalendarStatusLook on CalendarStatus {
  String label(AppLocalizations strings) => switch (this) {
    CalendarStatus.downloaded => ItemState.downloaded.label(strings),
    CalendarStatus.downloading => ItemState.downloading.label(strings),
    CalendarStatus.unmonitored => ItemState.unmonitored.label(strings),
    CalendarStatus.onAir => strings.calendarStatusOnAir,
    CalendarStatus.missing => ItemState.missing.label(strings),
    CalendarStatus.unaired => strings.calendarStatusUnaired,
  };

  String hint(AppLocalizations strings) => switch (this) {
    CalendarStatus.downloaded => strings.calendarStatusDownloadedHint,
    CalendarStatus.downloading => strings.calendarStatusDownloadingHint,
    CalendarStatus.unmonitored => strings.calendarStatusUnmonitoredHint,
    CalendarStatus.onAir => strings.calendarStatusOnAirHint,
    CalendarStatus.missing => strings.calendarStatusMissingHint,
    CalendarStatus.unaired => strings.calendarStatusUnairedHint,
  };

  IconData get icon => switch (this) {
    CalendarStatus.downloaded => ItemState.downloaded.icon,
    CalendarStatus.downloading => ItemState.downloading.icon,
    CalendarStatus.unmonitored => ItemState.unmonitored.icon,
    CalendarStatus.onAir => Icons.live_tv,
    CalendarStatus.missing => ItemState.missing.icon,
    CalendarStatus.unaired => ItemState.unreleased.icon,
  };

  bool get needsWord => switch (this) {
    CalendarStatus.downloaded ||
    CalendarStatus.downloading ||
    CalendarStatus.missing => false,
    CalendarStatus.onAir ||
    CalendarStatus.unaired ||
    CalendarStatus.unmonitored => true,
  };

  StateBadge badge(BuildContext context, {bool announce = true}) => StateBadge(
    tone: tone(context),
    icon: icon,
    word: label(AppLocalizations.of(context)),
    announce: announce,
  );

  Widget? tag(BuildContext context) => needsWord ? StatusChip(this) : null;

  StateTone tone(BuildContext context) {
    final colors = ItemStateColors.ofContext(context);
    return switch (this) {
      CalendarStatus.downloaded => colors.downloaded,
      CalendarStatus.downloading => colors.downloading,
      CalendarStatus.unmonitored => colors.unmonitored,
      CalendarStatus.onAir => colors.onAir,
      CalendarStatus.missing => colors.missing,
      CalendarStatus.unaired => colors.unreleased,
    };
  }
}

extension CalendarMarkerLook on CalendarMarker {
  String label(AppLocalizations strings) => switch (this) {
    CalendarMarker.seriesPremiere => strings.calendarMarkerSeriesPremiere,
    CalendarMarker.seasonPremiere => strings.calendarMarkerSeasonPremiere,
    CalendarMarker.midseasonFinale => strings.calendarMarkerMidseasonFinale,
    CalendarMarker.seasonFinale => strings.calendarMarkerSeasonFinale,
    CalendarMarker.seriesFinale => strings.calendarMarkerSeriesFinale,
    CalendarMarker.special => strings.calendarMarkerSpecial,
    CalendarMarker.cutoffNotMet => strings.calendarMarkerCutoffNotMet,
    CalendarMarker.missingAbsoluteNumber =>
      strings.calendarMarkerMissingAbsolute,
    CalendarMarker.sceneNumberingNotVerified =>
      strings.calendarMarkerSceneNotVerified,
  };

  IconData get icon => switch (this) {
    CalendarMarker.seriesPremiere => Icons.play_circle,
    CalendarMarker.seasonPremiere => Icons.play_circle_outline,
    CalendarMarker.midseasonFinale => Icons.pause_circle_outline,
    CalendarMarker.seasonFinale => Icons.stop_circle_outlined,
    CalendarMarker.seriesFinale => Icons.stop_circle,
    CalendarMarker.special => Icons.star_outline,
    CalendarMarker.cutoffNotMet => Icons.arrow_circle_up,
    CalendarMarker.missingAbsoluteNumber => Icons.numbers,
    CalendarMarker.sceneNumberingNotVerified => Icons.rule,
  };
}

List<CalendarMarker> orderedMarkers(Set<CalendarMarker> markers) => [
  for (final marker in CalendarMarker.values)
    if (markers.contains(marker)) marker,
];

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {this.count, super.key});

  final CalendarStatus status;

  final int? count;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final count = this.count;
    final word = status.label(strings);
    return StateChip(
      tone: status.tone(context),
      icon: status.icon,
      text: count == null ? word : strings.calendarStatusCount(count, word),
    );
  }
}

class MarkerChip extends StatelessWidget {
  const MarkerChip(this.marker, {super.key});

  final CalendarMarker marker;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(marker.icon, size: scaler.scale(14), color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                marker.label(AppLocalizations.of(context)),
                style: theme.textTheme.labelSmall?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
