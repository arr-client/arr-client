import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../artwork/row_thumbnail.dart';

/// Which episode of its series [episode] is.
///
/// An anime episode also by its absolute number, a daily one by its air date.
String historyEpisodeLabel(
  BuildContext context,
  AppLocalizations strings,
  Episode episode,
) => episodeNumbering(
  context,
  episode,
  episode.seasonNumber == 0
      ? strings.historySpecialCode(episode.episodeNumber)
      : strings.historyEpisodeCode(episode.seasonNumber, episode.episodeNumber),
);

/// Which episode of its series [episode] is, for an event whose record embeds
/// it, as the rows of the download queue say it: `S01E13`, with an anime's
/// absolute number after it and a daily series' day before it.
String historyEventEpisodeLabel(
  BuildContext context,
  AppLocalizations strings,
  QueueEpisode episode,
) {
  final code = strings.wantedEpisodeNumber(
    '${episode.seasonNumber}'.padLeft(2, '0'),
    '${episode.episodeNumber}'.padLeft(2, '0'),
  );
  return queueEpisodeNumbering(context, episode, code) ?? code;
}

/// One event of a history: what happened, to which release, when, and what the
/// server says about it. A grab that is [markable] can be marked as failed.
class HistoryEventTile extends StatelessWidget {
  const HistoryEventTile(
    this.event, {
    this.episode,
    this.instanceName,
    this.markable = false,
    this.onMarkFailed,
    super.key,
  });

  final HistoryEvent event;

  /// The episode the event is about, in the history of a whole series.
  final Episode? episode;

  /// Set where several instances are shown.
  final String? instanceName;

  final bool markable;

  /// Null while the event cannot be marked.
  final VoidCallback? onMarkFailed;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final (label, icon) = switch (event.eventType) {
      HistoryEventType.grabbed => (
        strings.historyGrabbed,
        Icons.download_outlined,
      ),
      HistoryEventType.imported => (
        strings.historyImported,
        Icons.download_done,
      ),
      HistoryEventType.failed => (strings.historyFailed, Icons.error_outline),
      HistoryEventType.renamed => (
        strings.historyRenamed,
        Icons.drive_file_rename_outline,
      ),
      HistoryEventType.deleted => (
        strings.historyDeleted,
        Icons.delete_outline,
      ),
      HistoryEventType.ignored => (
        strings.historyIgnored,
        Icons.do_not_disturb_on_outlined,
      ),
      HistoryEventType.other => (strings.historyOther, Icons.history),
    };
    // Only the values the user has a name for; the rest are the server's
    // internals.
    String? detail(String key) => serverText(event.details[key]);
    final details = [
      if (detail('message') case final value?) strings.historyMessage(value),
      if (detail('reason') case final value?) strings.historyReason(value),
      if (detail('indexer') case final value?) strings.historyIndexer(value),
      if (detail('downloadClientName') ?? detail('downloadClient')
          case final value?)
        strings.historyDownloadClient(value),
      if (detail('releaseGroup') case final value?)
        strings.historyReleaseGroup(value),
    ];

    // The episode of a series' history is the library's; in the overall
    // history it is the one the record embeds.
    final episodeLabel = switch ((episode, event.episode)) {
      (final episode?, _) => historyEpisodeLabel(context, strings, episode),
      (_, final embedded?) => historyEventEpisodeLabel(
        context,
        strings,
        embedded,
      ),
      _ => null,
    };
    final state = switch (event.eventType) {
      HistoryEventType.imported => ItemState.downloaded,
      HistoryEventType.grabbed => ItemState.downloading,
      HistoryEventType.failed => ItemState.missing,
      HistoryEventType.ignored => ItemState.unmonitored,
      _ => null,
    };
    final tone = state == null
        ? null
        : ItemStateColors.ofContext(context).of(state);
    final thumbnail = switch ((episode, event.episode, event.itemRef)) {
      (final episode?, _, _) => EpisodeThumbnail(
        instanceId: episode.ref.instanceId,
        images: episode.images,
        title: episode.parentTitle ?? event.sourceTitle,
      ),
      (_, final embedded?, final ref?) => EpisodeThumbnail(
        instanceId: ref.instanceId,
        images: embedded.images,
        title: event.sourceTitle,
      ),
      _ => null,
    };
    final tile = MergeSemantics(
      child: ListTile(
        contentPadding: tone == null
            ? EdgeInsets.zero
            : const EdgeInsetsDirectional.only(start: 12),
        tileColor: tone?.container,
        titleAlignment: ListTileTitleAlignment.top,
        leading: thumbnail ?? Icon(icon, color: tone?.accent),
        title: thumbnail == null
            ? Text(label)
            : Row(
                children: [
                  Icon(icon, size: 18, color: tone?.accent),
                  const SizedBox(width: 6),
                  Flexible(child: Text(label)),
                ],
              ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (episodeLabel != null) Text(episodeLabel),
            if (serverText(event.sourceTitle) case final title?) Text(title),
            Text(
              strings.historyDateAndTime(
                formatDay(context, event.date),
                formatTime(context, event.date),
              ),
            ),
            for (final line in details) Text(line),
            if (instanceName case final name?) Text(name),
          ],
        ),
      ),
    );
    final marked = state == null
        ? tile
        : StateAccent(state: state, child: tile);
    if (!markable || event.eventType != HistoryEventType.grabbed) return marked;

    // What a screen reader says of the button, which is not read as a part of
    // the event.
    final target = [
      serverText(event.sourceTitle) ?? strings.historyUntitled,
      ?episodeLabel,
      ?instanceName,
    ].join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        marked,
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: onMarkFailed,
            child: Text(
              strings.historyMarkFailed,
              semanticsLabel: strings.historyMarkFailedOf(target),
            ),
          ),
        ),
      ],
    );
  }
}
