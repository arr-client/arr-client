library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import '../sonarr_routes.dart';
import 'episode_row_look.dart';
import 'labels.dart';
import 'series_header_parts.dart';
import 'sonarr_controllers.dart';
import 'sonarr_sources.dart';

final _target48 = IconButton.styleFrom(minimumSize: const Size(48, 48));

class EpisodeRow extends ConsumerStatefulWidget {
  const EpisodeRow({
    required this.sources,
    required this.series,
    required this.episode,
    required this.seriesImages,
    required this.seriesTitle,
    required this.seriesMonitored,
    required this.columns,
    required this.isNew,
    required this.isStale,
    super.key,
  });

  final SonarrSources sources;

  final ItemRef series;

  final Episode episode;

  final List<MediaImage> seriesImages;

  final String seriesTitle;

  final bool seriesMonitored;

  final Set<EpisodeColumn> columns;

  final bool isNew;

  final bool isStale;

  @override
  ConsumerState<EpisodeRow> createState() => _EpisodeRowState();
}

class _EpisodeRowState extends ConsumerState<EpisodeRow> {
  bool? _monitored;
  var _saving = false;
  var _searching = false;

  MediaTarget get _target => MediaTarget(widget.episode.ref);

  Future<void> _reload() async {
    final key = (widget.sources, widget.series);
    await Future.wait([
      ref.read(episodesProvider(key).notifier).reload(),
      ref.read(seriesProvider(key).notifier).reload(),
    ]);
  }

  Future<void> _setMonitored(bool value) async {
    final strings = SonarrLocalizations.of(context);
    setState(() {
      _monitored = value;
      _saving = true;
    });
    final result = await runAction<void>(
      context,
      action: () => widget.sources.library.setMonitored(_target, value),
      acceptedMessage: value
          ? strings.episodeMonitorOnAccepted
          : strings.episodeMonitorOffAccepted,
      onRefresh: () => unawaited(_reload()),
      onGone: () => unawaited(_reload()),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (result is Err) _monitored = null;
    });
    if (result is Ok) await _reload();
    if (mounted) setState(() => _monitored = null);
  }

  Future<void> _search() async {
    setState(() => _searching = true);
    await runAction<Command>(
      context,
      action: () => widget.sources.commands.search([_target]),
      acceptedMessage: commandAcceptedMessage(
        UiLocalizations.of(context),
        CommandAction.search,
      ),
      onRefresh: () {},
      onGone: () => unawaited(_reload()),
    );
    if (mounted) setState(() => _searching = false);
  }

  Future<void> _interactive() async {
    await widget.sources.navigator.openReleases(_target);
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final episode = widget.episode;
    final now = DateTime.now().toUtc();
    final status = EpisodeRowStatus.of(episode, now: now);
    final look = rowStatusLook(strings, ui, episode, status);
    final markers = rowMarkers(episode);
    final code = episodeCode(strings, episode);
    final numbering = episodeLabel(context, strings, episode);
    final scene = hasSceneNumbering(episode)
        ? strings.sceneNumbering(
            strings.episodeCode(
              episode.sceneSeasonNumber!,
              episode.sceneEpisodeNumber!,
            ),
          )
        : null;
    final aired = episode.airDateUtc;
    final dated =
        aired != null &&
        (episode.seriesType != SeriesType.daily || episode.airDay == null);
    final airShown = dated
        ? formatCompactWhen(context, aired, now: DateTime.now())
        : null;
    final airText = dated
        ? showRelativeDates(context)
              ? strings.airedRelative(
                  formatDay(context, aired),
                  relativeText(strings, aired, DateTime.now()),
                )
              : formatDay(context, aired)
        : null;
    final facts = _facts(context, strings, episode);
    final title = strings.numberedEpisode(
      episode.episodeNumber,
      episodeTitle(strings, episode),
    );
    final spoken = strings.rowSpoken(
      code,
      title,
      [
        for (final marker in markers) markerText(strings, marker),
        ?airText,
        ?scene,
        look.text,
        if (widget.isNew) NewMarker.spoken(ui, null),
        if (!episode.monitored && status != EpisodeRowStatus.unmonitored)
          ui.notMonitored,
        ...facts,
      ].join(strings.separator),
    );
    final monitored = _monitored ?? episode.monitored;
    final canMonitor = widget.seriesMonitored && !widget.isStale && !_saving;
    final monitorLabel = widget.seriesMonitored
        ? strings.rowMonitorLabel(code)
        : strings.rowMonitorBlocked(code);
    final tone = ItemStateColors.ofContext(context).of(look.tone);
    final monitorAction = RowAction(
      icon: monitored ? Icons.bookmark_border : Icons.bookmark,
      label: monitored ? ui.rowActionUnmonitor : ui.rowActionMonitor,
      spoken: monitored
          ? strings.rowUnmonitorLabel(code)
          : strings.rowMonitorLabel(code),
      onInvoke: canMonitor ? () => unawaited(_setMonitored(!monitored)) : null,
    );
    final searchAction = RowAction(
      icon: Icons.search,
      label: ui.rowActionSearch,
      spoken: strings.rowSearchLabel(code),
      onInvoke:
          widget.isStale ||
              _searching ||
              !widget.sources.commands.supports(CommandAction.search, _target)
          ? null
          : () => unawaited(_search()),
    );
    final wide = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.3;
    final showWord =
        wide ||
        look.tone.needsWord ||
        status == EpisodeRowStatus.grabbed ||
        (status == EpisodeRowStatus.queued && episode.queueProgress != null);
    final quality = status == EpisodeRowStatus.downloaded && !wide
        ? episode.file?.quality?.name
        : null;
    return SwipeActions(
      dismissKey: ValueKey(episode.ref),
      start: searchAction,
      end: monitorAction,
      child: StateAccent(
        state: look.tone,
        child: Material(
          color: StateAccent.tint(context, look.tone),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                container: true,
                button: true,
                label: spoken,
                customSemanticsActions: rowSemanticsActions([
                  searchAction,
                  monitorAction,
                ]),
                excludeSemantics: true,
                onTap: () => unawaited(
                  context.push<void>(itemRoute(episode.ref).location),
                ),
                child: InkWell(
                  onTap: () => unawaited(
                    context.push<void>(itemRoute(episode.ref).location),
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 16,
                      end: 8,
                      top: 8,
                      bottom: 4,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StateThumbnail(
                          thumbnail: ArtworkThumbnail(
                            images: [...episode.images, ...widget.seriesImages],
                            artwork: widget.sources.artwork,
                            title: widget.seriesTitle,
                            width: wide ? 40 : 80,
                          ),
                          badge: wide
                              ? const SizedBox.shrink()
                              : StateBadge(
                                  tone: tone,
                                  icon: look.icon,
                                  word: look.text,
                                  announce: false,
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              if (numbering != code) Text(numbering),
                              ?(scene == null ? null : Text(scene)),
                              ?(airShown == null ? null : Text(airShown)),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  if (showWord)
                                    StateChip(
                                      tone: tone,
                                      icon: look.icon,
                                      text: look.text,
                                    ),
                                  if (quality != null) Text(quality),
                                  if (widget.isNew) const NewMarker(),
                                  for (final marker in markers)
                                    RowMarkerChip(marker),
                                ],
                              ),
                              if (!episode.monitored &&
                                  status != EpisodeRowStatus.unmonitored)
                                const MonitoredLine(monitored: false),
                              if (facts.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(facts.join(strings.separator)),
                                ),
                            ],
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  children: [
                    Semantics(
                      toggled: monitored,
                      child: IconButton(
                        tooltip: monitorLabel,
                        style: _target48,
                        isSelected: monitored,
                        icon: const Icon(Icons.bookmark_border),
                        selectedIcon: const Icon(Icons.bookmark),
                        onPressed: canMonitor
                            ? () => unawaited(_setMonitored(!monitored))
                            : null,
                      ),
                    ),
                    if (widget.sources.commands.supports(
                      CommandAction.search,
                      _target,
                    ))
                      IconButton(
                        tooltip: strings.rowSearchLabel(code),
                        style: _target48,
                        icon: const Icon(Icons.search),
                        onPressed: widget.isStale || _searching
                            ? null
                            : () => unawaited(_search()),
                      ),
                    IconButton(
                      tooltip: strings.rowInteractiveLabel(code),
                      style: _target48,
                      icon: const Icon(Icons.manage_search),
                      onPressed: widget.isStale
                          ? null
                          : () => unawaited(_interactive()),
                    ),
                  ],
                ),
              ),
              if (!widget.seriesMonitored)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: 16,
                    end: 16,
                    bottom: 8,
                  ),
                  child: Text(
                    strings.rowMonitorBlocked(code),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<String> _facts(
    BuildContext context,
    SonarrLocalizations strings,
    Episode episode,
  ) {
    final file = episode.file;
    final columns = widget.columns;
    return [
      if (columns.contains(EpisodeColumn.runtime))
        if (episode.runtime case final runtime?)
          strings.rowRuntime(runtime.inMinutes),
      if (file != null) ...[
        if (columns.contains(EpisodeColumn.languages) &&
            file.languages.isNotEmpty)
          strings.rowLanguages(
            file.languages
                .map((language) => language.name)
                .join(strings.listSeparator),
          ),
        if (columns.contains(EpisodeColumn.codecs))
          ...[file.video, file.audio].nonNulls,
        if (columns.contains(EpisodeColumn.releaseGroup))
          if (file.releaseGroup case final group?)
            strings.rowReleaseGroup(group),
        if (columns.contains(EpisodeColumn.customFormats)) ...[
          if (file.customFormats.isNotEmpty)
            strings.rowCustomFormats(
              file.customFormats.join(strings.listSeparator),
            ),
          if (file.customFormatScore case final score?)
            strings.rowCustomFormatScore(score),
        ],
        if (columns.contains(EpisodeColumn.size) && file.size > 0)
          formatBytes(context, file.size),
        if (columns.contains(EpisodeColumn.path)) ?file.relativePath,
      ],
    ];
  }
}
