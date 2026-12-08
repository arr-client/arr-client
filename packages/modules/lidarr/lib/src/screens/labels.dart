library;

import 'package:core/core.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/lidarr_localizations.dart';

const _albumTypes = ['Album', 'EP', 'Single', 'Broadcast', 'Other'];

String albumTypeOf(Album album) => album.albumType ?? 'Other';

int compareAlbumTypes(String a, String b) {
  int place(String type) {
    final index = _albumTypes.indexOf(type);
    return index < 0 ? _albumTypes.length : index;
  }

  final order = place(a).compareTo(place(b));
  return order != 0 ? order : a.compareTo(b);
}

String albumTypeName(LidarrLocalizations strings, String type) =>
    switch (type) {
      'Album' => strings.oneAlbum,
      'EP' => strings.oneEp,
      'Single' => strings.oneSingle,
      'Broadcast' => strings.oneBroadcast,
      'Other' => strings.oneOther,
      _ => type,
    };

String albumTypeLabel(LidarrLocalizations strings, String type) =>
    switch (type) {
      'Album' => strings.typeAlbum,
      'EP' => strings.typeEp,
      'Single' => strings.typeSingle,
      'Broadcast' => strings.typeBroadcast,
      'Other' => strings.typeOther,
      _ => type,
    };

String trackTitle(LidarrLocalizations strings, Track track) =>
    track.title.isEmpty ? strings.untitledTrack : track.title;

String numberedTrack(LidarrLocalizations strings, Track track) {
  final title = trackTitle(strings, track);
  return track.trackNumber.isEmpty
      ? title
      : strings.numberedTrack(track.trackNumber, title);
}

String trackLength(LidarrLocalizations strings, Duration duration) {
  final number = NumberFormat('0', strings.localeName);
  final twoDigits = NumberFormat('00', strings.localeName);
  return strings.length(
    number.format(duration.inMinutes),
    twoDigits.format(duration.inSeconds % 60),
  );
}

String editionName(LidarrLocalizations strings, AlbumEdition edition) {
  final title = edition.title.isEmpty
      ? strings.untitledEdition
      : edition.title;
  return switch (edition.disambiguation) {
    final disambiguation? => strings.editionTitled(title, disambiguation),
    null => title,
  };
}

String editionFacts(LidarrLocalizations strings, AlbumEdition edition) => [
  ?edition.format,
  if (edition.countries.isNotEmpty)
    edition.countries.join(strings.listSeparator),
  if (edition.labels.isNotEmpty) edition.labels.join(strings.listSeparator),
  if (edition.trackCount > 0) strings.editionTracks(edition.trackCount),
  if (edition.duration case final duration?) trackLength(strings, duration),
  ?edition.status,
].join(strings.separator);

({String label, IconData icon}) eventLook(
  LidarrLocalizations strings,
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
  HistoryEventType.retagged => (
    label: strings.eventRetagged,
    icon: Icons.sell_outlined,
  ),
  HistoryEventType.downloadImported => (
    label: strings.eventDownloadImported,
    icon: Icons.download_done,
  ),
  HistoryEventType.importIncomplete => (
    label: strings.eventImportIncomplete,
    icon: Icons.warning_amber_outlined,
  ),
  HistoryEventType.other => (label: strings.eventOther, icon: Icons.history),
};
