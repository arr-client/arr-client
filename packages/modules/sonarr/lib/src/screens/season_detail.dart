import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import '../sonarr_routes.dart';
import 'detail_parts.dart';
import 'episode_columns.dart';
import 'episode_row.dart';
import 'labels.dart';
import 'season_progress.dart';
import 'seen_series.dart';
import 'sonarr_actions.dart';
import 'sonarr_controllers.dart';
import 'sonarr_sources.dart';

class SeasonScreen extends ConsumerWidget {
  const SeasonScreen({
    required this.sources,
    required this.seriesId,
    required this.number,
    super.key,
  });

  final SonarrSources sources;

  final int seriesId;

  final int number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SonarrLocalizations.of(context);
    final series = sources.series(seriesId);
    final key = (sources, series);
    final state = ref.watch(episodesProvider(key));
    final seriesState = ref.watch(seriesProvider(key));
    final opened = ref.watch(seenOnOpenProvider(key));
    final columns = ref.watch(episodeColumnsProvider(sources));
    final known = switch (seriesState) {
      ViewData(:final value) => value,
      ViewLoading() || ViewError() => null,
    };
    final shown = switch ((state, seriesState)) {
      (
        ViewData(:final value, staleness: final own),
        ViewData(staleness: final ofSeries?),
      )
          when own == null || own.failure == null && ofSeries.failure != null =>
        ViewData(value, staleness: ofSeries),
      _ => state,
    };
    final target = MediaTarget(series, seasonNumber: number);
    Future<void> refresh() => Future.wait([
      ref.read(seriesProvider(key).notifier).refresh(),
      ref.read(episodesProvider(key).notifier).refresh(),
    ]);

    bool ofSeason(Episode episode) => episode.seasonNumber == number;

    return SonarrActionsScope(
      sources: sources,
      target: target,
      child: DetailPage(
        title: seasonName(strings, number),
        onRefresh: refresh,
        body: StateScaffold<List<Episode>>(
          state: shown,
          itemId: series,
          onRetry: () => unawaited(refresh()),
          isEmpty: (episodes) => !episodes.any(ofSeason),
          emptyMessage: strings.noEpisodes,
          builder: (context, all, {required isStale}) {
            final episodes = all.where(ofSeason).toList()
              ..sort((a, b) => a.episodeNumber.compareTo(b.episodeNumber));
            final season = known?.seasons
                .where((season) => season.number == number)
                .firstOrNull;
            final title = known?.title ?? episodes.firstOrNull?.parentTitle;
            final fresh = switch (seriesNewsOf(known, opened)) {
              final news? => newEpisodes(all, news.newCount),
              null => const <ItemRef>{},
            };
            return DetailScroll(
              slivers: [
                SliverList.list(
                  children: [
                    const SizedBox(height: 16),
                    if (title != null)
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    if (season != null)
                      SeasonProgress(
                        season: season,
                        downloading: episodes.any(
                          (episode) => episode.state == ItemState.downloading,
                        ),
                      ),
                    const SizedBox(height: 8),
                    SonarrActions(
                      sources: sources,
                      target: target,
                      monitored: season?.monitored,
                      isStale: isStale,
                    ),
                    Wrap(
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          icon: const Icon(Icons.tune),
                          label: Text(strings.rowOptions),
                          onPressed: () => unawaited(
                            showEpisodeColumnsSheet(context, sources),
                          ),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          icon: const Icon(Icons.folder_open),
                          label: Text(strings.manageFiles),
                          onPressed: () => unawaited(
                            context.push<void>(
                              filesRoute(series, season: number).location,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                SliverList.builder(
                  itemCount: episodes.length,
                  itemBuilder: (context, index) => EpisodeRow(
                    sources: sources,
                    series: series,
                    episode: episodes[index],
                    seriesImages: known?.images ?? const [],
                    seriesTitle: title ?? '',
                    seriesMonitored: known?.monitored ?? true,
                    columns: columns,
                    isNew: fresh.contains(episodes[index].ref),
                    isStale: isStale,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
