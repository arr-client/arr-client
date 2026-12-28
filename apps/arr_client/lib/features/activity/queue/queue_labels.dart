library;

import 'package:core/core.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'waiting_release.dart';

export 'waiting_release.dart' show isWaitingRelease;

String queueTitle(AppLocalizations strings, QueueItem item) =>
    item.title.isEmpty ? strings.queueUntitled : item.title;

String queueName(AppLocalizations strings, QueueItem item) =>
    item.movie?.label ??
    item.album?.label ??
    item.book?.label ??
    queueTitle(strings, item);

bool queueIsNamed(QueueItem item) =>
    item.movie != null || item.album != null || item.book != null;

List<MediaImage>? queueImages(QueueItem item) =>
    item.episode?.images ??
    item.movie?.images ??
    item.album?.images ??
    item.book?.images;

String queueStateLabel(AppLocalizations strings, QueueItem item) =>
    switch (item.trackedState) {
      TrackedState.importPending => strings.queueImportPending,
      TrackedState.importBlocked => strings.queueImportBlocked,
      TrackedState.importing => strings.queueImporting,
      TrackedState.imported => strings.queueImported,
      TrackedState.failedPending => strings.queueFailedPending,
      TrackedState.failed => strings.queueFailed,
      TrackedState.ignored => strings.queueIgnored,
      TrackedState.downloading || TrackedState.unknown => switch (item.status) {
        QueueStatus.queued => strings.queueQueued,
        QueueStatus.paused => strings.queuePaused,
        QueueStatus.downloading => strings.queueDownloading,
        QueueStatus.delayed => strings.queueDelayed,
        QueueStatus.completed => strings.queueCompleted,
        QueueStatus.warning => strings.queueWarning,
        QueueStatus.failed => strings.queueFailed,
        QueueStatus.downloadClientUnavailable => strings.queueClientUnavailable,
        QueueStatus.fallback => strings.queueFallback,
        QueueStatus.unknown => strings.queueStateUnknown,
      },
    };

ItemState queueItemState(QueueItem item) => switch (QueueEffect.of(item)) {
  QueueEffect.downloading => ItemState.downloading,
  QueueEffect.needsAttention => ItemState.needsAttention,
  QueueEffect.none =>
    item.trackedState == TrackedState.ignored
        ? ItemState.unmonitored
        : ItemState.downloaded,
};

String clientStateLabel(AppLocalizations strings, DownloadState state) =>
    switch (state) {
      DownloadState.queued => strings.clientStateQueued,
      DownloadState.downloading => strings.clientStateDownloading,
      DownloadState.paused => strings.clientStatePaused,
      DownloadState.stalled => strings.clientStateStalled,
      DownloadState.checking => strings.clientStateChecking,
      DownloadState.processing => strings.clientStateProcessing,
      DownloadState.seeding => strings.clientStateSeeding,
      DownloadState.completed => strings.clientStateCompleted,
      DownloadState.error => strings.clientStateError,
      DownloadState.unknown => strings.clientStateUnknown,
    };

String? queueSeverityLabel(AppLocalizations strings, QueueSeverity severity) =>
    switch (severity) {
      QueueSeverity.ok => null,
      QueueSeverity.warning => strings.queueSeverityWarning,
      QueueSeverity.error => strings.queueSeverityError,
      QueueSeverity.unknown => strings.queueSeverityUnknown,
    };

QueueSeverity queueShownSeverity(QueueItem item) =>
    QueueEffect.severityOf(item);

String queueHeadline(AppLocalizations strings, QueueItem item) => [
  ?queueSeverityLabel(strings, queueShownSeverity(item)),
  queueStateLabel(strings, item),
].join(' · ');

(IconData, Color) queueSeverityIcon(
  ColorScheme scheme,
  QueueSeverity severity,
) => switch (severity) {
  QueueSeverity.ok => (Icons.download_outlined, scheme.onSurfaceVariant),
  QueueSeverity.warning => (Icons.warning_amber_outlined, scheme.tertiary),
  QueueSeverity.error => (Icons.error_outline, scheme.error),
  QueueSeverity.unknown => (Icons.help_outline, scheme.onSurfaceVariant),
};

String? queueProtocolLabel(
  AppLocalizations strings,
  DownloadProtocol protocol,
) => switch (protocol) {
  DownloadProtocol.torrent => strings.queueTorrent,
  DownloadProtocol.usenet => strings.queueUsenet,
  DownloadProtocol.unknown => null,
};

String queuePercent(BuildContext context, double progress) =>
    NumberFormat.percentPattern(Localizations.localeOf(context).toString())
        .format((progress * 100).floor() / 100);

String? queueTimeLabel(BuildContext context, QueueItem item) {
  final eta = item.eta;
  if (eta == null) return null;
  final strings = AppLocalizations.of(context);
  final time = formatDuration(context, eta);
  return isWaitingRelease(item)
      ? strings.queueGrabbedIn(time)
      : strings.queueTimeLeft(time);
}

bool queueNeedsLook(QueueItem item) =>
    QueueEffect.of(item) == QueueEffect.needsAttention;

QueueSeverity queueGlanceSeverity(QueueItem item) =>
    queueNeedsLook(item) ? queueShownSeverity(item) : QueueSeverity.ok;

String? queueEpisodeCode(BuildContext context, QueueItem item) {
  final episode = item.episode;
  if (episode == null) return null;
  final code = AppLocalizations.of(context).wantedEpisodeNumber(
    '${episode.seasonNumber}'.padLeft(2, '0'),
    '${episode.episodeNumber}'.padLeft(2, '0'),
  );
  return queueEpisodeNumbering(context, episode, code) ?? code;
}

String queueCalmState(AppLocalizations strings, QueueItem item) =>
    switch (item.trackedState) {
      TrackedState.importPending => strings.queueImportPending,
      TrackedState.importBlocked => strings.queueGlanceNeedsChoice,
      TrackedState.importing => strings.queueImporting,
      TrackedState.imported => strings.queueGlanceReady,
      TrackedState.failedPending => strings.queueGlanceTryingAgain,
      TrackedState.failed => strings.queueGlanceDidNotDownload,
      TrackedState.ignored => strings.queueIgnored,
      TrackedState.downloading || TrackedState.unknown => switch (item.status) {
        QueueStatus.queued => strings.queueQueued,
        QueueStatus.paused => strings.queuePaused,
        QueueStatus.downloading => strings.queueDownloading,
        QueueStatus.delayed => strings.queueDelayed,
        QueueStatus.completed => strings.queueCompleted,
        QueueStatus.warning => strings.queueDownloading,
        QueueStatus.failed => strings.queueGlanceDidNotDownload,
        QueueStatus.downloadClientUnavailable => strings.queueGlanceStuck,
        QueueStatus.fallback => strings.queueGlanceFallback,
        QueueStatus.unknown => strings.queueGlanceUnknown,
      },
    };

String queueAttentionLine(AppLocalizations strings, QueueItem item) {
  if (item.trackedState == TrackedState.importBlocked) {
    return strings.queueGlanceNeedsChoice;
  }
  if (item.trackedState == TrackedState.failedPending) {
    return strings.queueGlanceTryingAgain;
  }
  return queueShownSeverity(item) == QueueSeverity.error
      ? strings.queueGlanceDidNotDownload
      : strings.queueGlanceStuck;
}

String queueGlanceLine(BuildContext context, QueueItem item) {
  final strings = AppLocalizations.of(context);
  final eta = item.eta;
  if (queueNeedsLook(item)) return queueAttentionLine(strings, item);
  if (isWaitingRelease(item)) {
    return eta == null
        ? strings.queueGlanceWaiting
        : strings.queueGlanceWaitingIn(formatDuration(context, eta));
  }
  if (item.trackedState == TrackedState.imported) {
    return strings.queueGlanceReady;
  }
  final coming =
      eta != null &&
      item.progress < 1 &&
      item.status == QueueStatus.downloading &&
      item.trackedState == TrackedState.downloading;
  return coming
      ? strings.queueGlanceReadyIn(formatDuration(context, eta))
      : queueCalmState(strings, item);
}

String queueGlanceSpoken(
  BuildContext context,
  QueueItem item,
  String name,
  String line,
) {
  final strings = AppLocalizations.of(context);
  if (isWaitingRelease(item)) {
    return strings.queueGlanceSpokenWaiting(name, line);
  }
  return strings.queueGlanceSpoken(
    name,
    strings.queueGlancePercentSpoken((item.progress * 100).floor()),
    line,
  );
}

String? queueColumnsLine(BuildContext context, QueueItem item) {
  final details = item.details;
  if (details == null) return null;
  final strings = AppLocalizations.of(context);
  final parts = [
    ?queueProtocolLabel(strings, item.protocol),
    ?details.indexer,
    if (details.languages.isNotEmpty) details.languages.join(', '),
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

String queueMoment(BuildContext context, DateTime moment) =>
    formatDayAndTime(context, moment);

String? queueTimingLine(BuildContext context, QueueItem item, DateTime now) {
  final details = item.details;
  if (details == null) return null;
  final strings = AppLocalizations.of(context);
  final added = details.added;
  final due = details.estimatedCompletion;
  final parts = [
    if (added != null)
      showRelativeDates(context)
          ? strings.queueAddedAgo(
              formatDuration(
                context,
                now.difference(added).isNegative
                    ? Duration.zero
                    : now.difference(added),
              ),
            )
          : strings.queueAddedOn(
              strings.historyDateAndTime(
                formatDay(context, added),
                formatTime(context, added),
              ),
            ),
    if (due != null && item.progress < 1 && !isWaitingRelease(item))
      strings.queueExpected(queueMoment(context, due)),
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}
