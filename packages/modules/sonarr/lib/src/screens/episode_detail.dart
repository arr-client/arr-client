import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import '../sonarr_routes.dart';
import 'detail_parts.dart';
import 'episode_airing.dart';
import 'episode_file_card.dart';
import 'episode_row_look.dart';
import 'episode_steps.dart';
import 'labels.dart';
import 'sonarr_actions.dart';
import 'sonarr_actions_controller.dart';
import 'sonarr_controllers.dart';
import 'sonarr_sources.dart';

class EpisodeScreen extends ConsumerWidget {
  const EpisodeScreen({
    required this.sources,
    required this.episodeId,
    super.key,
  });

  final SonarrSources sources;

  final int episodeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SonarrLocalizations.of(context);
    final item = sources.episode(episodeId);
    final key = (sources, item);
    final state = ref.watch(episodeProvider(key));

    Future<void> refresh() {
      DetailSlotScope.refresh(context, item);
      ref.invalidate(historyProvider(key));
      return ref.read(episodeProvider(key).notifier).refresh();
    }

    return SonarrActionsScope(
      sources: sources,
      target: MediaTarget(item),
      child: DetailPage(
        title: switch (state) {
          ViewData(:final value) => episodeLabel(context, strings, value),
          ViewLoading() || ViewError() => '',
        },
        onRefresh: refresh,
        body: StateScaffold<Episode>(
          state: state,
          itemId: item,
          onRetry: () => unawaited(refresh()),
          builder: (context, episode, {required isStale}) => _EpisodeBody(
            sources: sources,
            episode: episode,
            isStale: isStale,
            staleness: switch (state) {
              ViewData(:final staleness) => staleness,
              _ => null,
            },
          ),
        ),
      ),
    );
  }
}

class _EpisodeBody extends ConsumerWidget {
  const _EpisodeBody({
    required this.sources,
    required this.episode,
    required this.isStale,
    required this.staleness,
  });

  final SonarrSources sources;
  final Episode episode;
  final bool isStale;
  final Staleness? staleness;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SonarrLocalizations.of(context);
    final theme = Theme.of(context);
    final key = (sources, episode.ref);
    final history = ref.watch(historyProvider(key));
    final series = episode.parent;
    final overview = episode.overview;
    final file = episode.file;
    final target = MediaTarget(episode.ref);
    final deleting = ref.watch(
      sonarrActionsProvider((sources, target))
          .select((state) => state.deletingFile),
    );
    final screen = context;
    final status = EpisodeRowStatus.of(episode, now: DateTime.now().toUtc());
    final look = rowStatusLook(
      strings,
      UiLocalizations.of(context),
      episode,
      status,
    );
    final scene = hasSceneNumbering(episode)
        ? strings.sceneNumbering(
            strings.episodeCode(
              episode.sceneSeasonNumber!,
              episode.sceneEpisodeNumber!,
            ),
          )
        : null;
    final EpisodeNeighbours neighbours = switch (series) {
      final owner? => switch (ref.watch(episodesProvider((sources, owner)))) {
        ViewData(:final value) => episodeNeighbours(value, episode),
        _ => (previous: null, next: null),
      },
      null => (previous: null, next: null),
    };

    return DetailScroll(
      slivers: [
        SliverList.list(
          children: [
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) => Center(
                child: ArtworkThumbnail(
                  images: episode.images,
                  artwork: sources.artwork,
                  title: episode.parentTitle ?? '',
                  width: constraints.maxWidth < 640
                      ? constraints.maxWidth
                      : 640,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(
                episodeTitle(strings, episode),
                style: theme.textTheme.headlineSmall,
              ),
            ),
            Text(episodeLabel(context, strings, episode)),
            ?(scene == null ? null : Text(scene)),
            if (series != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ArtworkThumbnail(
                  images: [
                    for (final image in episode.images)
                      if (image.type != MediaImageType.screenshot) image,
                  ],
                  artwork: sources.artwork,
                  title: episode.parentTitle ?? '',
                  width: 64,
                ),
                title: Text(episode.parentTitle ?? strings.openSeries),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    unawaited(context.push<void>(itemRoute(series).location)),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                StateChip(
                  tone: ItemStateColors.ofContext(context).of(look.tone),
                  icon: look.icon,
                  text: look.text,
                ),
                for (final marker in rowMarkers(episode)) RowMarkerChip(marker),
              ],
            ),
            const SizedBox(height: 12),
            EpisodeAiring(episode: episode),
            if (episode.awaitsSearch)
              LastSearchedLine(
                searched: episode.lastSearchTime,
                reported: sources.reportsLastSearch,
                staleness: staleness,
              ),
            const SizedBox(height: 8),
            SonarrActions(
              sources: sources,
              target: target,
              monitored: episode.monitored,
              isStale: isStale,
            ),
            DetailSlot(
              DetailSlotName.downloadProgress,
              item: episode.ref,
              parent: series,
            ),
            if (overview != null && overview.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(overview),
            ],
            DetailSlot(
              DetailSlotName.subtitles,
              item: episode.ref,
              parent: series,
            ),
            SectionTitle(strings.file),
            if (file == null)
              Text(strings.noFile)
            else ...[
              FactList(episodeFileFacts(context, strings, file)),
              Wrap(
                spacing: 8,
                children: [
                  if (series != null)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      icon: const Icon(Icons.folder_open),
                      label: Text(strings.episodeFileOpenFiles),
                      onPressed: () => unawaited(
                        context.push<void>(filesRoute(series).location),
                      ),
                    ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: theme.colorScheme.error,
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: Text(strings.deleteFile),
                    onPressed: isStale || deleting
                        ? null
                        : () => unawaited(
                            deleteEpisodeFile(
                              screen,
                              ref,
                              sources,
                              episode,
                              file,
                            ),
                          ),
                  ),
                ],
              ),
            ],
            HistorySection(
              history: history.value,
              isLoading: history.isLoading,
              onRetry: () => ref.invalidate(historyProvider(key)),
              onShowAll: () =>
                  unawaited(sources.navigator.openHistory(episode.ref)),
            ),
            EpisodeSteps(neighbours: neighbours),
          ],
        ),
      ],
    );
  }
}
