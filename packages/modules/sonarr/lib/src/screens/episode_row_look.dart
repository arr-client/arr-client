library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';

typedef RowStatusLook = ({String text, IconData icon, ItemState tone});

RowStatusLook rowStatusLook(
  SonarrLocalizations strings,
  UiLocalizations ui,
  Episode episode,
  EpisodeRowStatus status,
) => switch (status) {
  EpisodeRowStatus.queued when episode.state == ItemState.needsAttention => (
    text: ItemState.needsAttention.stateLabel(ui),
    icon: ItemState.needsAttention.stateIcon,
    tone: ItemState.needsAttention,
  ),
  EpisodeRowStatus.queued => (
    text: switch (episode.queueProgress) {
      final progress? => strings.rowStatusDownloadingPercent(
        (progress * 100).floor(),
      ),
      null => strings.rowStatusDownloading,
    },
    icon: Icons.downloading,
    tone: ItemState.downloading,
  ),
  EpisodeRowStatus.grabbed => (
    text: strings.rowStatusGrabbed,
    icon: Icons.cloud_download_outlined,
    tone: ItemState.downloading,
  ),
  EpisodeRowStatus.downloaded => (
    text: switch (episode.file?.quality?.name) {
      final quality? => strings.rowStatusDownloadedAs(quality),
      null => strings.rowStatusDownloaded,
    },
    icon: Icons.check_circle,
    tone: ItemState.downloaded,
  ),
  EpisodeRowStatus.toBeAnnounced => (
    text: strings.rowStatusToBeAnnounced,
    icon: Icons.help_outline,
    tone: ItemState.unreleased,
  ),
  EpisodeRowStatus.unmonitored => (
    text: strings.rowStatusUnmonitored,
    icon: Icons.bookmark_border,
    tone: ItemState.unmonitored,
  ),
  EpisodeRowStatus.missing => (
    text: strings.rowStatusMissing,
    icon: Icons.error_outline,
    tone: ItemState.missing,
  ),
  EpisodeRowStatus.unaired => (
    text: strings.rowStatusNotAired,
    icon: Icons.schedule,
    tone: ItemState.unreleased,
  ),
};

const _shown = [
  CalendarMarker.seriesPremiere,
  CalendarMarker.seasonPremiere,
  CalendarMarker.midseasonFinale,
  CalendarMarker.seasonFinale,
  CalendarMarker.seriesFinale,
  CalendarMarker.special,
  CalendarMarker.cutoffNotMet,
  CalendarMarker.sceneNumberingNotVerified,
];

List<CalendarMarker> rowMarkers(Episode episode) => [
  for (final marker in _shown)
    if (episode.markers.contains(marker) &&
        (marker != CalendarMarker.sceneNumberingNotVerified ||
            hasSceneNumbering(episode)))
      marker,
];

bool hasSceneNumbering(Episode episode) =>
    episode.usesSceneNumbering &&
    episode.sceneSeasonNumber != null &&
    episode.sceneEpisodeNumber != null;

String markerText(SonarrLocalizations strings, CalendarMarker marker) =>
    switch (marker) {
      CalendarMarker.seriesPremiere => strings.markerSeriesPremiere,
      CalendarMarker.seasonPremiere => strings.markerSeasonPremiere,
      CalendarMarker.midseasonFinale => strings.markerMidseasonFinale,
      CalendarMarker.seasonFinale => strings.markerSeasonFinale,
      CalendarMarker.seriesFinale => strings.markerSeriesFinale,
      CalendarMarker.special => strings.markerSpecial,
      CalendarMarker.cutoffNotMet => strings.markerCutoffNotMet,
      CalendarMarker.sceneNumberingNotVerified =>
        strings.markerSceneNotVerified,
      CalendarMarker.missingAbsoluteNumber => '',
    };

IconData markerIcon(CalendarMarker marker) => switch (marker) {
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

class RowMarkerChip extends StatelessWidget {
  const RowMarkerChip(this.marker, {super.key});

  final CalendarMarker marker;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
            Icon(
              markerIcon(marker),
              size: MediaQuery.textScalerOf(context).scale(14),
              color: color,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                markerText(SonarrLocalizations.of(context), marker),
                style: theme.textTheme.labelSmall?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
