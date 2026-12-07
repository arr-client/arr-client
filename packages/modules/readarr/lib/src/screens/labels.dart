library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/readarr_localizations.dart';

String fileName(String path) => path.split(RegExp(r'[/\\]')).last;

({String label, IconData icon}) eventLook(
  ReadarrLocalizations strings,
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
