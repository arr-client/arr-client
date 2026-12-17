import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import '../subtitles_route.dart';
import 'labels.dart';
import 'poster_header.dart';
import 'profile_line.dart';
import 'read_controllers.dart';
import 'season_view.dart';

typedef _Look = ({IconData icon, StateTone tone, String word});

_Look _episodeLook(
  BuildContext context,
  BazarrLocalizations strings,
  EpisodeState state,
  int missing,
) {
  final colors = ItemStateColors.ofContext(context);
  return switch (state) {
    EpisodeState.complete => (
      icon: Icons.check_circle_outline,
      tone: colors.downloaded,
      word: strings.browseCoverageComplete,
    ),
    EpisodeState.missing => (
      icon: Icons.error_outline,
      tone: colors.missing,
      word: strings.browseWordMissing(missing),
    ),
    EpisodeState.extrasOnly => (
      icon: Icons.subtitles_off_outlined,
      tone: colors.partial,
      word: strings.wantedKindExtras,
    ),
    EpisodeState.noFile => (
      icon: Icons.videocam_off_outlined,
      tone: colors.unmonitored,
      word: strings.episodeNoFile,
    ),
    EpisodeState.unmonitored => (
      icon: Icons.visibility_off_outlined,
      tone: colors.unmonitored,
      word: strings.browseNotMonitored,
    ),
    EpisodeState.profileUnknown => (
      icon: Icons.help_outline,
      tone: colors.unmonitored,
      word: strings.profileUnknownWord,
    ),
    EpisodeState.noProfile => (
      icon: Icons.block,
      tone: colors.needsAttention,
      word: strings.browseCoverageNoProfile,
    ),
  };
}

_Look _seasonLook(
  BuildContext context,
  BazarrLocalizations strings,
  SeasonGroup group,
) {
  final look = _episodeLook(context, strings, group.state, group.missing);
  if (group.state != EpisodeState.noFile) return look;
  return (
    icon: Icons.folder_off_outlined,
    tone: look.tone,
    word: strings.browseNoEpisodeFiles,
  );
}

String _seasonName(BazarrLocalizations strings, int? season) =>
    switch (season) {
      null => strings.seasonOther,
      0 => strings.seasonSpecials,
      final number => strings.seasonName(number),
    };

sealed class _Item {
  const _Item();
}

final class _Head extends _Item {
  const _Head();
}

final class _Controls extends _Item {
  const _Controls(this.hidden);

  final int hidden;
}

final class _Nothing extends _Item {
  const _Nothing({
    required this.skipped,
    required this.noProfile,
    required this.profileUnknown,
  });

  final int skipped;

  final bool noProfile;

  final bool profileUnknown;
}

final class _Season extends _Item {
  const _Season(this.group, this.open);

  final SeasonGroup group;

  final bool open;
}

final class _Episode extends _Item {
  const _Episode(this.episode, this.state);

  final SubtitleTitle episode;

  final EpisodeState state;
}

class SubtitleSeriesScreen extends ConsumerStatefulWidget {
  const SubtitleSeriesScreen({required this.target, super.key});

  final MediaKey target;

  @override
  ConsumerState<SubtitleSeriesScreen> createState() =>
      _SubtitleSeriesScreenState();
}

class _SubtitleSeriesScreenState extends ConsumerState<SubtitleSeriesScreen> {
  var _missingOnly = false;
  final _opened = <int?, bool>{};

  MediaKey get target => widget.target;

  List<_Item> _items(List<SubtitleTitle> episodes, {required bool? profile}) {
    final groups = groupBySeason(
      episodes,
      missingOnly: _missingOnly,
      hasProfile: profile,
    );
    final hidden = _missingOnly
        ? hiddenByFilter(episodes, hasProfile: profile)
        : 0;
    final items = <_Item>[const _Head()];
    if (episodes.isEmpty) return items;
    items.add(_Controls(hidden));
    if (groups.isEmpty) {
      items.add(
        _Nothing(
          skipped: episodes
              .where(
                (episode) =>
                    episodeStateOf(episode) == EpisodeState.noFile ||
                    episodeStateOf(episode) == EpisodeState.unmonitored,
              )
              .length,
          noProfile: profile == false,
          profileUnknown: profile == null,
        ),
      );
    }
    for (final group in groups) {
      final open = _opened[group.season] ?? !group.collapsedByDefault;
      items.add(_Season(group, open));
      if (!open) continue;
      for (final (index, episode) in group.episodes.indexed) {
        items.add(_Episode(episode, group.states[index]));
      }
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final provider = episodesProvider(target);
    final name = ref.watch(seriesNameProvider(target)).value;
    Future<void> refresh() {
      ref.invalidate(seriesTitleProvider(target));
      return ref.read(provider.notifier).reload();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(serverText(name) ?? strings.episodes),
        actions: [
          IconButton(
            tooltip: strings.refresh,
            icon: const Icon(Icons.refresh),
            onPressed: () => unawaited(refresh()),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: refresh,
          child: StateScaffold<List<SubtitleTitle>>(
            state: ref.watch(provider),
            onRetry: () => unawaited(refresh()),
            itemId: target.media,
            builder: (context, episodes, {required isStale}) {
              final profile = ref
                  .watch(seriesTitleProvider(target))
                  .value
                  ?.hasProfile;
              final items = _items(episodes, profile: profile);
              return LayoutBuilder(
                builder: (context, constraints) => ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(
                    horizontal: screenMargin(constraints.maxWidth),
                    vertical: 8,
                  ),
                  itemCount: episodes.isEmpty ? 2 : items.length,
                  itemBuilder: (context, index) {
                    if (episodes.isEmpty) {
                      return index == 0
                          ? _header(strings, name)
                          : Text(strings.seriesNoEpisodes);
                    }
                    return switch (items[index]) {
                      _Head() => _header(strings, name),
                      _Controls(:final hidden) => _Filter(
                        selected: _missingOnly,
                        hidden: hidden,
                        onChanged: (value) =>
                            setState(() => _missingOnly = value),
                      ),
                      _Nothing(
                        :final skipped,
                        :final noProfile,
                        :final profileUnknown,
                      ) =>
                        _NothingMissing(
                          skipped: skipped,
                          noProfile: noProfile,
                          profileUnknown: profileUnknown,
                          onShowAll: () => setState(() => _missingOnly = false),
                        ),
                      _Season(:final group, :final open) => _SeasonHeading(
                        group: group,
                        open: open,
                        onToggle: () =>
                            setState(() => _opened[group.season] = !open),
                      ),
                      _Episode(:final episode, :final state) => _EpisodeRow(
                        episode: episode,
                        state: state,
                        onOpen: () => unawaited(
                          context.push<void>(
                            mediaRoute(
                              target.source.instanceId,
                              episode.media,
                            ).location,
                          ),
                        ),
                      ),
                    };
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header(BazarrLocalizations strings, String? name) {
    final series = ref.watch(seriesTitleProvider(target)).value;
    return PosterHeader(
      source: target.source,
      image: series?.poster,
      title: serverText(name) ?? strings.episodes,
      child: ProfileLine(source: target.source, title: series),
    );
  }
}

class _Filter extends StatelessWidget {
  const _Filter({
    required this.selected,
    required this.hidden,
    required this.onChanged,
  });

  final bool selected;

  final int hidden;

  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final tone = ItemStateColors.ofContext(context).missing;
    final base = ChipTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ChipTheme(
            data: base.copyWith(
              backgroundColor: tone.container,
              selectedColor: tone.container,
              side: BorderSide(color: tone.accent, width: selected ? 2.5 : 1),
              labelStyle: theme.textTheme.labelLarge?.copyWith(
                color: tone.onContainer,
                fontWeight: selected ? FontWeight.bold : null,
              ),
            ),
            child: WrappingChip.filter(
              label: strings.missingOnlyChip,
              selected: selected,
              avatar: Icon(Icons.error_outline, color: tone.accent),
              onSelected: onChanged,
            ),
          ),
          if (selected)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Semantics(
                liveRegion: true,
                child: Text(strings.missingOnlyHidden(hidden)),
              ),
            ),
        ],
      ),
    );
  }
}

class _NothingMissing extends StatelessWidget {
  const _NothingMissing({
    required this.skipped,
    required this.noProfile,
    required this.profileUnknown,
    required this.onShowAll,
  });

  final int skipped;

  final bool noProfile;

  final bool profileUnknown;

  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              noProfile
                  ? strings.missingOnlyNoProfile
                  : profileUnknown
                  ? strings.missingOnlyProfileUnknown
                  : skipped == 0
                  ? strings.missingOnlyNone
                  : strings.missingOnlyNoneSkipped(skipped),
            ),
          ),
          TextButton(
            onPressed: onShowAll,
            child: Text(strings.missingOnlyShowAll),
          ),
        ],
      ),
    );
  }
}

class _SeasonHeading extends StatelessWidget {
  const _SeasonHeading({
    required this.group,
    required this.open,
    required this.onToggle,
  });

  final SeasonGroup group;

  final bool open;

  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final look = _seasonLook(context, strings, group);
    final tone = look.tone;
    final name = _seasonName(strings, group.season);
    final coverage = group.state == EpisodeState.profileUnknown
        ? strings.profileUnknownNote
        : strings.browseEpisodesCovered(group.complete, group.total);
    final withoutFile = group.noFile > 0 && group.noFile < group.total
        ? strings.seasonWithoutFile(group.noFile)
        : null;
    final notMonitored =
        group.unmonitored > 0 && group.unmonitored < group.total
        ? strings.seasonNotMonitored(group.unmonitored)
        : null;
    final onTone = theme.textTheme.bodyMedium?.copyWith(
      color: tone.onContainer,
    );
    final spoken = strings.seasonHeadingLabel(
      look.word,
      name,
      [coverage, ?withoutFile, ?notMonitored].join(', '),
      open ? strings.seasonExpanded : strings.seasonCollapsed,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Material(
        color: tone.container,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        clipBehavior: Clip.antiAlias,
        child: StateAccent.toned(
          tone: tone,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              start: StateAccent.barWidth,
            ),
            child: Semantics(
              header: true,
              container: true,
              button: true,
              expanded: open,
              label: spoken,
              onTap: onToggle,
              child: ExcludeSemantics(
                child: InkWell(
                  onTap: onToggle,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            StateBadge(
                              tone: tone,
                              icon: look.icon,
                              word: look.word,
                              announce: false,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(color: tone.onContainer),
                                  ),
                                  Text(
                                    look.word,
                                    style: onTone?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(coverage, style: onTone),
                                  if (withoutFile != null)
                                    Text(withoutFile, style: onTone),
                                  if (notMonitored != null)
                                    Text(notMonitored, style: onTone),
                                ],
                              ),
                            ),
                            Icon(
                              open ? Icons.expand_less : Icons.expand_more,
                              color: tone.onContainer,
                            ),
                          ],
                        ),
                        if (group.total > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: LinearProgressIndicator(
                              value: group.complete / group.total,
                              minHeight: 8,
                              borderRadius: BorderRadius.circular(4),
                              color: ItemStateColors.ofContext(context)
                                  .downloaded
                                  .accent,
                              backgroundColor: tone.onContainer.withValues(
                                alpha: 0.25,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EpisodeRow extends StatelessWidget {
  const _EpisodeRow({
    required this.episode,
    required this.state,
    required this.onOpen,
  });

  final SubtitleTitle episode;

  final EpisodeState state;

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final look = _episodeLook(context, strings, state, episode.missing.length);
    final tone = look.tone;
    final title = serverText(episode.title) ?? strings.untitled;
    final languages = !needsSubtitles(state)
        ? null
        : strings.missingLanguages(languageList(strings, episode.missing));
    final files = strings.fileCount(episode.files.length);
    final label = strings.browseRowLabel(
      look.word,
      title,
      [?languages, files].join('. '),
    );
    final onTone = theme.textTheme.bodyMedium?.copyWith(
      color: tone.onContainer,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: tone.container,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        clipBehavior: Clip.antiAlias,
        child: StateAccent.toned(
          tone: tone,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              start: StateAccent.barWidth,
            ),
            child: Semantics(
              container: true,
              button: true,
              label: label,
              onTap: onOpen,
              child: ExcludeSemantics(
                child: InkWell(
                  onTap: onOpen,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StateBadge(
                          tone: tone,
                          icon: look.icon,
                          word: look.word,
                          announce: false,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: tone.onContainer,
                                ),
                              ),
                              Text(
                                look.word,
                                style: onTone?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (languages != null)
                                Text(languages, style: onTone),
                              Text(files, style: onTone),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: tone.onContainer),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
