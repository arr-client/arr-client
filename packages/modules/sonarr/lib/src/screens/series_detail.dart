import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import 'detail_parts.dart';
import 'labels.dart';
import 'season_card.dart';
import 'season_expansion.dart';
import 'seen_series.dart';
import 'series_facts.dart';
import 'series_header_parts.dart';
import 'series_steps.dart';
import 'sonarr_actions.dart';
import 'sonarr_controllers.dart';
import 'sonarr_sources.dart';

class SeriesDetailScreen extends ConsumerWidget {
  const SeriesDetailScreen({
    required this.sources,
    required this.seriesId,
    super.key,
  });

  final SonarrSources sources;

  final int seriesId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = sources.series(seriesId);
    final key = (sources, item);
    final state = ref.watch(seriesProvider(key));
    ref
      ..listen(episodesProvider(key), (_, _) {})
      ..listen(seenOnOpenProvider(key), (_, _) {});
    Future<void> refresh() async {
      DetailSlotScope.refresh(context, item);
      ref
        ..invalidate(historyProvider(key))
        ..invalidate(optionsProvider(sources));
      await Future.wait([
        ref.read(seriesProvider(key).notifier).refresh(),
        ref.read(episodesProvider(key).notifier).refresh(),
      ]);
    }

    return SonarrActionsScope(
      sources: sources,
      target: MediaTarget(item),
      child: DetailPage(
        title: switch (state) {
          ViewData(:final value) => value.title,
          ViewLoading() || ViewError() => '',
        },
        onRefresh: refresh,
        share: switch (state) {
          ViewData(:final value, :final staleness)
              when staleness?.failure is! NotFound =>
            ShareTitle.ofSeries(value),
          _ => null,
        },
        menu: switch (state) {
          ViewData(:final staleness) when staleness?.failure is! NotFound =>
            SeriesMenu(
              sources: sources,
              series: item,
              isStale: staleness != null,
            ),
          _ => null,
        },
        body: StateScaffold<Series>(
          state: state,
          itemId: item,
          onRetry: () => unawaited(refresh()),
          builder: (context, series, {required isStale}) => SeenAfterOpen(
            sources: sources,
            series: series,
            isStale: isStale,
            child: _SeriesBody(
              sources: sources,
              series: series,
              isStale: isStale,
            ),
          ),
        ),
      ),
    );
  }
}

class _SeriesBody extends ConsumerWidget {
  const _SeriesBody({
    required this.sources,
    required this.series,
    required this.isStale,
  });

  final SonarrSources sources;
  final Series series;
  final bool isStale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SonarrLocalizations.of(context);
    final key = (sources, series.ref);
    final options =
        ref.watch(optionsProvider(sources)).value ?? const <ServerOption>[];
    final history = ref.watch(historyProvider(key));
    final episodes = switch (ref.watch(episodesProvider(key))) {
      ViewData(:final value) => {
        for (final episode in value) episode.ref: episode,
      },
      ViewLoading() || ViewError() => const <ItemRef, Episode>{},
    };
    final news = seriesNewsOf(series, ref.watch(seenOnOpenProvider(key)));
    final seasons = [...series.seasons]
      ..sort((a, b) => b.number.compareTo(a.number));
    final numbers = [for (final season in seasons) season.number];
    final expansion = ref.watch(seasonExpansionProvider(series.ref));
    final overview = series.overview;
    final links = seriesLinks(series.ids);

    return DetailScroll(
      slivers: [
        SliverList.list(
          children: [
            const SizedBox(height: 16),
            SeriesHeader(
              sources: sources,
              series: series,
              news: news,
              isStale: isStale,
            ),
            const SizedBox(height: 23),
            SonarrActions(
              sources: sources,
              target: MediaTarget(series.ref),
              monitored: series.monitored,
              isStale: isStale,
              searchInHeader: SeriesHeader.offersSearch(
                sources,
                series,
                now: DateTime.now(),
              ),
            ),
            if (overview != null && overview.isNotEmpty) ...[
              SectionTitle(strings.synopsis),
              ExpandableText(overview),
              const SizedBox(height: 8),
            ],
            DetailSlot(
              DetailSlotName.watchProviders,
              item: series.ref,
              tmdbId: series.ids.tmdb,
            ),
            DetailSlot(
              DetailSlotName.castAndTrailer,
              item: series.ref,
              tmdbId: series.ids.tmdb,
              title: series.title,
            ),
            DetailSlot(
              DetailSlotName.moreLikeThis,
              item: series.ref,
              tmdbId: series.ids.tmdb,
            ),
            SeriesSteps(sourcesKey: key),
            DetailSlot(DetailSlotName.downloadProgress, item: series.ref),
            DetailSlot(
              DetailSlotName.requestedInSeerr,
              item: series.ref,
              tmdbId: series.ids.tmdb,
            ),
            if (series.previousAiring case final date?)
              AiringLine(
                name: strings.previousAiring,
                icon: Icons.history,
                date: date,
              ),
            if (series.nextAiring case final date?)
              AiringLine(
                name: strings.nextAiring,
                icon: Icons.event,
                date: date,
              ),
            DetailSlot(DetailSlotName.subtitles, item: series.ref),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SectionTitle(strings.seasons),
                if (seasons.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      final controller = ref.read(
                        seasonExpansionProvider(series.ref).notifier,
                      );
                      if (expansion.allOpen(numbers)) {
                        controller.collapseAll();
                      } else {
                        controller.expandAll(numbers);
                      }
                    },
                    child: Text(
                      expansion.allOpen(numbers)
                          ? strings.collapseAllSeasons
                          : strings.expandAllSeasons,
                    ),
                  ),
              ],
            ),
            if (seasons.isEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: StateChip(
                  tone: ItemState.needsAttention.tone(context),
                  icon: ItemState.needsAttention.stateIcon,
                  text: strings.noSeasons,
                ),
              ),
          ],
        ),
        SliverList.builder(
          itemCount: seasons.length,
          itemBuilder: (context, index) => SeasonCard(
            sources: sources,
            series: series.ref,
            seriesTitle: series.title,
            seriesImages: series.images,
            seriesMonitored: series.monitored,
            season: seasons[index],
            isStale: isStale,
            downloading: episodes.values.any(
              (episode) =>
                  episode.seasonNumber == seasons[index].number &&
                  episode.state == ItemState.downloading,
            ),
            listed: episodes.values.any(
              (episode) => episode.seasonNumber == seasons[index].number,
            ),
            expanded: expansion.isOpen(seasons[index].number, numbers),
            onToggle: () => ref
                .read(seasonExpansionProvider(series.ref).notifier)
                .toggle(seasons[index].number, numbers),
          ),
        ),
        SliverList.list(
          children: [
            SectionTitle(strings.details),
            ExpandableFacts(_facts(strings, options)),
          ],
        ),
        SliverToBoxAdapter(
          child: HistorySection(
            history: history.value,
            isLoading: history.isLoading,
            onRetry: () => ref.invalidate(historyProvider(key)),
            onShowAll: () =>
                unawaited(sources.navigator.openHistory(series.ref)),
            episodeOf: (item) => switch (episodes[item]) {
              final episode? => episodeLabel(context, strings, episode),
              null => null,
            },
          ),
        ),
        SliverList.list(
          children: [
            if (links.isNotEmpty) ...[
              const SizedBox(height: 8),
              SeriesLinks(links),
            ],
            AlternateTitlesButton(series.alternateTitles),
          ],
        ),
      ],
    );
  }

  List<(String, String)> _facts(
    SonarrLocalizations strings,
    List<ServerOption> options,
  ) {
    String? option(ServerOptionKind kind, int id) => options
        .where((option) => option.kind == kind && option.id == id)
        .firstOrNull
        ?.label;
    final profile = switch (series.qualityProfileId) {
      final id? => option(ServerOptionKind.qualityProfile, id),
      null => null,
    };
    final tags = [
      for (final id in series.tagIds) ?option(ServerOptionKind.tag, id),
    ]..sort();
    final oneDecimal = NumberFormat.decimalPatternDigits(
      locale: strings.localeName,
      decimalDigits: 1,
    );
    String score(Rating rating) {
      final value = oneDecimal.format(rating.value);
      return [
        if (rating.source.isEmpty)
          value
        else
          strings.ratingFrom(rating.source, value),
        if (rating.votes case final votes? when votes > 0) strings.votes(votes),
      ].join(strings.separator);
    }

    return [
      if (series.ratings.isNotEmpty)
        (strings.rating, series.ratings.map(score).join('\n')),
      if (series.genres.isNotEmpty)
        (strings.genres, series.genres.join(strings.listSeparator)),
      if (series.originalLanguage case final language?)
        (strings.originalLanguage, language),
      if (seriesTypeLabel(strings, series.seriesType) case final type?)
        (strings.seriesType, type),
      if (profile != null) (strings.qualityProfile, profile),
      if (tags.isNotEmpty) (strings.tags, tags.join(strings.listSeparator)),
      if (series.path case final path?) (strings.path, path),
    ];
  }
}
