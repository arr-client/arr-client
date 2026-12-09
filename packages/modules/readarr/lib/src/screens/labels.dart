library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/readarr_localizations.dart';

String fileName(String path) => path.split(RegExp(r'[/\\]')).last;

String editionName(ReadarrLocalizations strings, Edition edition) =>
    edition.title.isEmpty ? strings.untitledEdition : edition.title;

List<String> editionFacts(ReadarrLocalizations strings, Edition edition) => [
  ?edition.format,
  ?edition.language,
  ?edition.publisher,
  ?edition.disambiguation,
  if (edition.pageCount case final count?) strings.pages(count),
];

List<String> editionIdentifiers(
  ReadarrLocalizations strings,
  Edition edition,
) => [
  if (edition.isbn case final isbn?) strings.isbn(isbn),
  if (edition.asin case final asin?) strings.asin(asin),
];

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
