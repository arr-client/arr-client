import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';

typedef HistoryKindStyle = ({String label, IconData icon, ItemState? state});

String historySubjectLine(
  AppLocalizations strings,
  MediaKind? kind,
  String name,
) => switch (kind) {
  MediaKind.movie => strings.historyDetailMovie(name),
  MediaKind.album => strings.historyDetailAlbum(name),
  MediaKind.book => strings.historyDetailBook(name),
  _ => strings.historyDetailSeries(name),
};

HistoryKindStyle historyKindStyle(
  AppLocalizations strings,
  HistoryEventType type,
) => switch (type) {
  HistoryEventType.grabbed => (
    label: strings.historyGrabbed,
    icon: Icons.download_outlined,
    state: ItemState.downloading,
  ),
  HistoryEventType.imported => (
    label: strings.historyImported,
    icon: Icons.download_done,
    state: ItemState.downloaded,
  ),
  HistoryEventType.failed => (
    label: strings.historyFailed,
    icon: Icons.error_outline,
    state: ItemState.missing,
  ),
  HistoryEventType.renamed => (
    label: strings.historyRenamed,
    icon: Icons.drive_file_rename_outline,
    state: null,
  ),
  HistoryEventType.deleted => (
    label: strings.historyDeleted,
    icon: Icons.delete_outline,
    state: null,
  ),
  HistoryEventType.ignored => (
    label: strings.historyIgnored,
    icon: Icons.do_not_disturb_on_outlined,
    state: ItemState.unmonitored,
  ),
  HistoryEventType.retagged => (
    label: strings.historyRetagged,
    icon: Icons.sell_outlined,
    state: null,
  ),
  HistoryEventType.downloadImported => (
    label: strings.historyDownloadImported,
    icon: Icons.download_done,
    state: ItemState.downloaded,
  ),
  HistoryEventType.importIncomplete => (
    label: strings.historyImportIncomplete,
    icon: Icons.warning_amber_outlined,
    state: ItemState.needsAttention,
  ),
  HistoryEventType.other => (
    label: strings.historyOther,
    icon: Icons.history,
    state: null,
  ),
};
