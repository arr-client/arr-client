library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';

typedef SeriesStatusLook = ({
  String label,
  String meaning,
  IconData icon,
  StateTone tone,
});

SeriesStatusLook? seriesStatusLook(
  BuildContext context,
  SonarrLocalizations strings,
  SeriesStatus status,
) {
  final colors = ItemStateColors.ofContext(context);
  return switch (status) {
    SeriesStatus.continuing => (
      label: strings.statusContinuing,
      meaning: strings.statusMeaningContinuing,
      icon: Icons.play_circle_outline,
      tone: colors.onAir,
    ),
    SeriesStatus.ended => (
      label: strings.statusEnded,
      meaning: strings.statusMeaningEnded,
      icon: Icons.stop_circle_outlined,
      tone: colors.unmonitored,
    ),
    SeriesStatus.upcoming => (
      label: strings.statusUpcoming,
      meaning: strings.statusMeaningUpcoming,
      icon: Icons.schedule,
      tone: colors.unreleased,
    ),
    SeriesStatus.deleted => (
      label: strings.statusDeleted,
      meaning: strings.statusMeaningDeleted,
      icon: Icons.delete_outline,
      tone: colors.missing,
    ),
    SeriesStatus.unknown => null,
  };
}

String? seriesTypeLabel(SonarrLocalizations strings, SeriesType type) =>
    switch (type) {
      SeriesType.standard => strings.typeStandard,
      SeriesType.daily => strings.typeDaily,
      SeriesType.anime => strings.typeAnime,
      SeriesType.unknown => null,
    };

String seasonName(SonarrLocalizations strings, int number) =>
    number == 0 ? strings.specials : strings.seasonNumber(number);

String episodeCode(SonarrLocalizations strings, Episode episode) =>
    episode.seasonNumber == 0
    ? strings.specialCode(episode.episodeNumber)
    : strings.episodeCode(episode.seasonNumber, episode.episodeNumber);

String episodeLabel(
  BuildContext context,
  SonarrLocalizations strings,
  Episode episode,
) => episodeNumbering(context, episode, episodeCode(strings, episode));

String episodeTitle(SonarrLocalizations strings, Episode episode) =>
    episode.title.isEmpty ? strings.untitledEpisode : episode.title;

({String label, IconData icon}) eventLook(
  SonarrLocalizations strings,
  HistoryEventType type,
) => switch (type) {
  HistoryEventType.grabbed => (
    label: strings.eventGrabbed,
    icon: Icons.cloud_download_outlined,
  ),
  HistoryEventType.imported => (
    label: strings.eventImported,
    icon: Icons.download_done,
  ),
  HistoryEventType.failed => (
    label: strings.eventFailed,
    icon: Icons.error_outline,
  ),
  HistoryEventType.renamed => (
    label: strings.eventRenamed,
    icon: Icons.drive_file_rename_outline,
  ),
  HistoryEventType.deleted => (
    label: strings.eventDeleted,
    icon: Icons.delete_outline,
  ),
  HistoryEventType.ignored => (
    label: strings.eventIgnored,
    icon: Icons.do_not_disturb_on_outlined,
  ),
  HistoryEventType.other ||
  HistoryEventType.retagged ||
  HistoryEventType.downloadImported ||
  HistoryEventType.importIncomplete => (
    label: strings.eventOther,
    icon: Icons.history,
  ),
};
