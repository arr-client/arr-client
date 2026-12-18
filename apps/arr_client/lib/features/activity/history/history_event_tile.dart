import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../artwork/row_thumbnail.dart';
import 'history_kinds.dart';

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

class HistoryEventTile extends StatelessWidget {
  const HistoryEventTile(
    this.event, {
    this.episode,
    this.instanceName,
    this.showDay = true,
    this.markable = false,
    this.onMarkFailed,
    this.onOpen,
    super.key,
  });

  final HistoryEvent event;

  final Episode? episode;

  final String? instanceName;

  final bool showDay;

  final bool markable;

  final VoidCallback? onMarkFailed;

  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final (:label, :icon, :state) = historyKindStyle(strings, event.eventType);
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

    final episodeLabel = switch ((episode, event.episode)) {
      (final episode?, _) => historyEpisodeLabel(context, strings, episode),
      (_, final embedded?) => historyEventEpisodeLabel(
        context,
        strings,
        embedded,
      ),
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
      (_, _, final ref?)
          when ref.kind == MediaKind.album && event.images.isNotEmpty =>
        CoverThumbnail(instanceId: ref.instanceId, images: event.images),
      (_, _, final ref?)
          when (ref.kind == MediaKind.book || ref.kind == MediaKind.movie) &&
              event.images.isNotEmpty =>
        PosterThumbnail(
          instanceId: ref.instanceId,
          kind: ref.kind,
          images: event.images,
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
        onTap: onOpen,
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
            if (event.itemRef?.kind case final kind?
                when kind == MediaKind.movie ||
                    kind == MediaKind.album ||
                    kind == MediaKind.book)
              if (serverText(event.seriesTitle) case final name?)
                Text(historySubjectLine(strings, kind, name)),
            if (episodeLabel != null) Text(episodeLabel),
            if (serverText(event.sourceTitle) case final title?) Text(title),
            Text(
              showDay
                  ? strings.historyDateAndTime(
                      formatDay(context, event.date),
                      formatTime(context, event.date),
                    )
                  : formatTime(context, event.date),
              semanticsLabel: strings.historyDateAndTime(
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
