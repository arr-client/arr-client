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
import 'rename_page.dart';
import 'season_progress.dart';
import 'sonarr_actions.dart';
import 'sonarr_actions_controller.dart';
import 'sonarr_controllers.dart';
import 'sonarr_sources.dart';

const _everyEvent = 1 << 30;

enum _SeasonEntry { search, interactive, rename, history, episodes }

class SeasonCard extends ConsumerWidget {
  const SeasonCard({
    required this.sources,
    required this.series,
    required this.seriesTitle,
    required this.seriesImages,
    required this.seriesMonitored,
    required this.season,
    required this.downloading,
    required this.listed,
    required this.expanded,
    required this.onToggle,
    required this.isStale,
    super.key,
  });

  final SonarrSources sources;

  final ItemRef series;

  final String seriesTitle;

  final List<MediaImage> seriesImages;

  final bool seriesMonitored;

  final Season season;

  final bool downloading;

  final bool listed;

  final bool expanded;

  final VoidCallback onToggle;

  final bool isStale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SonarrLocalizations.of(context);
    final target = MediaTarget(series, seasonNumber: season.number);
    final key = (sources, target);
    final name = seasonName(strings, season.number);
    final state = seasonState(season, downloading: downloading);
    final hasEpisodes = season.totalEpisodeCount > 0 || listed;
    final actions = ref.watch(sonarrActionsProvider(key));
    final progress = season.episodeCount > 0
        ? strings.episodeProgress(season.episodeFileCount, season.episodeCount)
        : strings.episodeTotal(season.totalEpisodeCount);
    final label = hasEpisodes
        ? strings.seasonHeaderLabel(
            name,
            progress,
            state.stateLabel(UiLocalizations.of(context)),
          )
        : '$name, ${strings.noEpisodes}';

    return SonarrActionsScope(
      sources: sources,
      target: target,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: StateAccent(
          state: state,
          child: Material(
            color: StateAccent.tint(context, state),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  container: true,
                  button: true,
                  expanded: expanded,
                  label: label,
                  onTap: onToggle,
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: onToggle,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          16,
                          8,
                          8,
                          8,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _poster(),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _summary(
                                context,
                                strings,
                                name,
                                hasEpisodes,
                              ),
                            ),
                            Icon(
                              expanded ? Icons.expand_less : Icons.expand_more,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: _monitor(context, ref, strings, actions, key),
                      ),
                      if (hasEpisodes)
                        _menu(context, ref, strings, name, key, target),
                    ],
                  ),
                ),
                if (expanded)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      16,
                      0,
                      16,
                      12,
                    ),
                    child: _details(context, strings, actions, hasEpisodes),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  int? _monitoredEpisodes(WidgetRef ref) => ref.watch(
    episodesProvider((sources, series)).select(
      (state) => switch (state) {
        ViewData(:final value) =>
          value
              .where(
                (episode) =>
                    episode.seasonNumber == season.number && episode.monitored,
              )
              .length,
        ViewLoading() || ViewError() => null,
      },
    ),
  );

  Widget _poster() => ExcludeSemantics(
    child: SizedBox(
      width: 48,
      height: 72,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: ArtworkPoster(
          kind: MediaKind.series,
          images: [...season.images, ...seriesImages],
          artwork: sources.artwork,
          width: 48,
          title: seriesTitle,
        ),
      ),
    ),
  );

  Widget _summary(
    BuildContext context,
    SonarrLocalizations strings,
    String name,
    bool hasEpisodes,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(name, style: Theme.of(context).textTheme.titleMedium),
      if (hasEpisodes) ...[
        SeasonProgress(season: season, downloading: downloading),
        if (season.sizeOnDisk > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(formatBytes(context, season.sizeOnDisk)),
          ),
      ] else
        Text(strings.noEpisodes),
    ],
  );

  Widget _monitor(
    BuildContext context,
    WidgetRef ref,
    SonarrLocalizations strings,
    SonarrActionsState actions,
    TargetKey key,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MonitorSwitch(
        value: actions.monitored ?? season.monitored,
        saving: actions.savingMonitored,
        onChanged: isStale || !seriesMonitored
            ? null
            : (value) =>
                  unawaited(_setMonitored(context, ref, strings, key, value)),
      ),
      if (!seriesMonitored)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(strings.seasonMonitorNeedsSeries),
        ),
    ],
  );

  Future<void> _setMonitored(
    BuildContext context,
    WidgetRef ref,
    SonarrLocalizations strings,
    TargetKey key,
    bool monitored,
  ) {
    final controller = ref.read(sonarrActionsProvider(key).notifier);
    return runAction<void>(
      context,
      action: () => controller.setMonitored(monitored),
      acceptedMessage: monitored
          ? strings.seasonMonitorOnAccepted
          : strings.seasonMonitorOffAccepted,
      onRefresh: () => unawaited(controller.reload()),
      onGone: () => unawaited(controller.reload()),
    );
  }

  Widget _menu(
    BuildContext context,
    WidgetRef ref,
    SonarrLocalizations strings,
    String name,
    TargetKey key,
    MediaTarget target,
  ) {
    final commands = ref.watch(
      sonarrActionsProvider(key).select((state) => state.commands),
    );
    final monitoredEpisodes = _monitoredEpisodes(ref);
    final searchReason = !seriesMonitored
        ? strings.seasonSearchNeedsSeries
        : monitoredEpisodes == 0
        ? strings.seasonSearchNoMonitored
        : null;
    return PopupMenuButton<_SeasonEntry>(
      tooltip: strings.seasonActions(name),
      onSelected: (entry) => unawaited(switch (entry) {
        _SeasonEntry.search => _search(
          context,
          ref,
          strings,
          name,
          key,
          monitoredEpisodes ?? season.episodeCount,
        ),
        _SeasonEntry.interactive => openFlow(
          ref,
          key,
          () => sources.navigator.openReleases(target),
        ),
        _SeasonEntry.rename => openFlow(
          ref,
          key,
          () => openRenamePreview(
            context,
            sources,
            series,
            season: season.number,
          ),
        ),
        _SeasonEntry.history => _history(context, strings, name, target),
        _SeasonEntry.episodes => context.push<void>(
          seasonRoute(series, season.number).location,
        ),
      }),
      itemBuilder: (context) => [
        if (sources.commands.supports(CommandAction.search, target))
          PopupMenuItem(
            value: _SeasonEntry.search,
            enabled:
                searchReason == null &&
                !isStale &&
                !(commands[CommandAction.search]?.busy ?? false),
            child: searchReason == null
                ? Text(strings.seasonSearch)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.seasonSearch,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        searchReason,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
          ),
        PopupMenuItem(
          value: _SeasonEntry.interactive,
          enabled: !isStale,
          child: Text(strings.interactiveSearch),
        ),
        PopupMenuItem(
          value: _SeasonEntry.rename,
          enabled: !isStale,
          child: Text(strings.previewRename),
        ),
        PopupMenuItem(
          value: _SeasonEntry.history,
          child: Text(strings.seasonHistory),
        ),
        PopupMenuItem(
          value: _SeasonEntry.episodes,
          child: Text(strings.seasonEpisodes),
        ),
      ],
    );
  }

  Future<void> _search(
    BuildContext context,
    WidgetRef ref,
    SonarrLocalizations strings,
    String name,
    TargetKey key,
    int monitoredEpisodes,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: strings.searchSeasonTitle(name),
      target: '$seriesTitle, $name',
      consequence: strings.searchSeasonConsequence(monitoredEpisodes),
      confirmLabel: strings.searchSeasonConfirm,
      destructive: false,
    );
    if (!confirmed || !context.mounted) return;
    await startCommand(context, ref, key, CommandAction.search);
  }

  Future<void> _history(
    BuildContext context,
    SonarrLocalizations strings,
    String name,
    MediaTarget target,
  ) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _SeasonHistory(
      sources: sources,
      target: target,
      title: strings.seasonHistoryTitle(name),
    ),
  );

  Widget _details(
    BuildContext context,
    SonarrLocalizations strings,
    SonarrActionsState actions,
    bool hasEpisodes,
  ) {
    final theme = Theme.of(context);
    Widget fact(String name, String value) => MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(name, style: theme.textTheme.bodyMedium)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!hasEpisodes)
          Text(strings.noEpisodes)
        else ...[
          fact(strings.seasonInfoTotal, '${season.totalEpisodeCount}'),
          fact(strings.seasonInfoMonitored, '${season.episodeCount}'),
          fact(strings.seasonInfoFiles, '${season.episodeFileCount}'),
          fact(strings.seasonInfoSize, formatBytes(context, season.sizeOnDisk)),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.tonalIcon(
              icon: const Icon(Icons.list),
              label: Text(strings.seasonEpisodes),
              onPressed: () => unawaited(
                context.push<void>(seasonRoute(series, season.number).location),
              ),
            ),
          ),
        ],
        for (final action in CommandAction.values)
          if (actions.commands[action] case final progress?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: CommandProgressView(action: action, progress: progress),
            ),
      ],
    );
  }
}

class _SeasonHistory extends ConsumerWidget {
  const _SeasonHistory({
    required this.sources,
    required this.target,
    required this.title,
  });

  final SonarrSources sources;

  final MediaTarget target;

  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SonarrLocalizations.of(context);
    final key = (sources, target);
    final history = ref.watch(seasonHistoryProvider(key));
    final episodes = switch (ref.watch(
      episodesProvider((sources, target.item)),
    )) {
      ViewData(:final value) => {
        for (final episode in value) episode.ref: episode,
      },
      ViewLoading() || ViewError() => const <ItemRef, Episode>{},
    };
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          const SizedBox(height: 8),
          HistorySection(
            titled: false,
            limit: _everyEvent,
            history: history.value,
            isLoading: history.isLoading,
            onRetry: () => ref.invalidate(seasonHistoryProvider(key)),
            episodeOf: (item) => switch (episodes[item]) {
              final episode? => episodeLabel(context, strings, episode),
              null => null,
            },
          ),
        ],
      ),
    );
  }
}
