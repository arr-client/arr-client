import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import '../sonarr_routes.dart';
import 'detail_parts.dart';
import 'labels.dart';
import 'season_progress.dart';
import 'sonarr_actions.dart';
import 'sonarr_controllers.dart';
import 'sonarr_sources.dart';

/// The episodes of one season.
///
/// A season is no item of its own, so it has no detail slots: they are on the
/// screens of its series and of its episodes.
class SeasonScreen extends ConsumerWidget {
  /// Creates a [SeasonScreen] of season [number] of the series [seriesId].
  const SeasonScreen({
    required this.sources,
    required this.seriesId,
    required this.number,
    super.key,
  });

  /// The instance's.
  final SonarrSources sources;

  /// The series.
  final int seriesId;

  /// The season; 0 holds specials.
  final int number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SonarrLocalizations.of(context);
    final series = sources.series(seriesId);
    final key = (sources, series);
    final state = ref.watch(episodesProvider(key));
    final seriesState = ref.watch(seriesProvider(key));
    final known = switch (seriesState) {
      ViewData(:final value) => value,
      ViewLoading() || ViewError() => null,
    };
    // The season's switch comes from the series: where that is out of date,
    // the screen says so, with why.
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
                      // Not said while the series is not there.
                      monitored: season?.monitored,
                      isStale: isStale,
                    ),
                  ],
                ),
                // Built as it scrolls into view: a season may hold hundreds.
                SliverList.builder(
                  itemCount: episodes.length,
                  itemBuilder: (context, index) => _EpisodeRow(
                    episode: episodes[index],
                    artwork: sources.artwork,
                    seriesImages: known?.images ?? const [],
                    seriesTitle: title ?? '',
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

class _EpisodeRow extends StatelessWidget {
  const _EpisodeRow({
    required this.episode,
    required this.artwork,
    required this.seriesImages,
    required this.seriesTitle,
  });

  final Episode episode;
  final ArtworkLoader artwork;

  final List<MediaImage> seriesImages;
  final String seriesTitle;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final file = episode.file;
    final code = episodeCode(strings, episode);
    // What the series is named by; the same as the code for any other.
    final numbering = episodeLabel(context, strings, episode);
    return StateAccent(
      state: episode.state,
      child: ListTile(
        contentPadding: const EdgeInsetsDirectional.only(start: 12, end: 16),
        tileColor: StateAccent.tint(context, episode.state),
        leading: ArtworkThumbnail(
          images: [...episode.images, ...seriesImages],
          artwork: artwork,
          title: seriesTitle,
          width: MediaQuery.textScalerOf(context).scale(14) > 14 * 1.3
              ? 40
              : 80,
        ),
        title: Text(
          strings.numberedEpisode(
            episode.episodeNumber,
            episodeTitle(strings, episode),
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (numbering != code) Text(numbering),
            if (episode.airDateUtc case final aired?
                when episode.seriesType != SeriesType.daily ||
                    episode.airDay == null)
              Text(formatDay(context, aired)),
            ItemStateLine(episode.state),
            if (!episode.monitored && episode.state != ItemState.unmonitored)
              const MonitoredLine(monitored: false),
            if (file != null)
              Text(
                [
                  ?file.quality?.name,
                  if (file.size > 0) formatBytes(context, file.size),
                ].join(strings.separator),
              ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () =>
            unawaited(context.push<void>(itemRoute(episode.ref).location)),
      ),
    );
  }
}
