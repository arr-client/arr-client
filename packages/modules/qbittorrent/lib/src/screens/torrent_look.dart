library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/qbittorrent_localizations.dart';
import '../models/torrent.dart';

typedef TorrentLook = ({IconData icon, StateTone tone, String word});

TorrentLook lookOf(
  BuildContext context,
  QbittorrentLocalizations strings,
  Torrent torrent,
) {
  final colors = ItemStateColors.ofContext(context);
  return switch (torrent.state) {
    TorrentState.downloading => (
      icon: Icons.downloading,
      tone: colors.downloading,
      word: strings.torrentStateDownloading,
    ),
    TorrentState.metadata => (
      icon: Icons.cloud_sync_outlined,
      tone: colors.downloading,
      word: strings.torrentStateMetadata,
    ),
    TorrentState.stalled => (
      icon: Icons.hourglass_empty,
      tone: colors.needsAttention,
      word: strings.torrentStateStalled,
    ),
    TorrentState.queued => (
      icon: Icons.low_priority,
      tone: colors.needsAttention,
      word: strings.torrentStateQueued,
    ),
    TorrentState.paused => (
      icon: Icons.pause_circle_outline,
      tone: colors.needsAttention,
      word: strings.torrentStatePaused,
    ),
    TorrentState.stopped => (
      icon: Icons.stop_circle_outlined,
      tone: colors.needsAttention,
      word: strings.torrentStateStopped,
    ),
    TorrentState.completedQueued => (
      icon: Icons.check_circle,
      tone: colors.downloaded,
      word: strings.torrentStateCompletedQueued,
    ),
    TorrentState.completedPaused => (
      icon: Icons.check_circle,
      tone: colors.downloaded,
      word: strings.torrentStateCompletedPaused,
    ),
    TorrentState.completedStopped => (
      icon: Icons.check_circle,
      tone: colors.downloaded,
      word: strings.torrentStateCompletedStopped,
    ),
    TorrentState.seeding => (
      icon: Icons.upload,
      tone: colors.downloaded,
      word: strings.torrentStateSeeding,
    ),
    TorrentState.seedingIdle => (
      icon: Icons.upload,
      tone: colors.downloaded,
      word: strings.torrentStateSeedingIdle,
    ),
    TorrentState.checking => (
      icon: Icons.fact_check_outlined,
      tone: colors.unmonitored,
      word: strings.torrentStateChecking,
    ),
    TorrentState.allocating => (
      icon: Icons.storage,
      tone: colors.unmonitored,
      word: strings.torrentStateAllocating,
    ),
    TorrentState.moving => (
      icon: Icons.drive_file_move_outlined,
      tone: colors.unmonitored,
      word: strings.torrentStateMoving,
    ),
    TorrentState.error => (
      icon: Icons.error_outline,
      tone: colors.missing,
      word: strings.torrentStateError,
    ),
    TorrentState.missingFiles => (
      icon: Icons.folder_off_outlined,
      tone: colors.missing,
      word: strings.torrentStateMissingFiles,
    ),
    TorrentState.unknown => (
      icon: Icons.help_outline,
      tone: colors.unmonitored,
      word: switch (serverText(torrent.wireState)) {
        final wire? when wire != 'unknown' => strings.torrentStateUnknownNamed(
          wire,
        ),
        _ => strings.torrentStateUnknown,
      },
    ),
  };
}
