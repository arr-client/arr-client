import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/seasons.dart';
import '../l10n/generated/seerr_localizations.dart';
import 'seasons_controller.dart';
import 'seerr_source.dart';
import 'standing_look.dart';

class SeasonScreen extends ConsumerWidget {
  const SeasonScreen({
    required this.source,
    required this.wanted,
    required this.number,
    super.key,
  });

  final SeerrSource source;

  final DiscoveryRef wanted;

  final int number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SeerrLocalizations.of(context);
    final key = (source: source, tmdbId: wanted.tmdbId, number: number);
    final state = switch (ref.watch(seasonEpisodesProvider(key))) {
      AsyncData(value: Ok(:final value)) => ViewData(value),
      AsyncData(value: Err(:final error)) => ViewError<SeasonEpisodes>(error),
      AsyncError() => const ViewError<SeasonEpisodes>(MalformedResponse()),
      AsyncLoading() => const ViewLoading<SeasonEpisodes>(),
    };
    void refresh() => ref.invalidate(seasonEpisodesProvider(key));
    return Scaffold(
      appBar: AppBar(
        title: Text(seasonName(strings, number)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.refresh,
            onPressed: refresh,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: StateScaffold<SeasonEpisodes>(
          state: state,
          onRetry: refresh,
          builder: (context, season, {required isStale}) =>
              _Episodes(season: season),
        ),
      ),
    );
  }
}

class _Episodes extends StatelessWidget {
  const _Episodes({required this.season});

  final SeasonEpisodes season;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        padding: EdgeInsets.all(screenMargin(constraints.maxWidth)),
        children: [
          Text(strings.seasonTracking),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(
              strings.episodesTitle,
              style: theme.textTheme.titleMedium,
            ),
          ),
          if (season.episodes.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(strings.episodesNone),
            ),
          for (final episode in season.episodes) _EpisodeRow(episode: episode),
        ],
      ),
    );
  }
}

class _EpisodeRow extends StatelessWidget {
  const _EpisodeRow({required this.episode});

  final SeasonEpisode episode;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final name = serverText(episode.name);
    final aired = episode.airDate;
    final overview = serverText(episode.overview);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name == null
                  ? strings.episodeNumber(episode.number)
                  : strings.episodeLine(episode.number, name),
              style: theme.textTheme.titleSmall,
            ),
            if (aired != null)
              Text(strings.episodeAirDate(formatDay(context, aired))),
            if (overview != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(overview),
              ),
          ],
        ),
      ),
    );
  }
}
