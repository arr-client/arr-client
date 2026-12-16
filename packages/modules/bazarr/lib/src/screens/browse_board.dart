library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import '../models/language_profile.dart';
import 'bazarr_source.dart';
import 'browse_view.dart';
import 'labels.dart';
import 'list_controllers.dart';
import 'paged_list.dart';
import 'poster_thumb.dart';
import 'profile_label.dart';
import 'read_controllers.dart';

typedef _Look = ({IconData icon, StateTone tone, String word});

_Look _look(
  BuildContext context,
  BazarrLocalizations strings,
  SubtitleTitle title,
) {
  final colors = ItemStateColors.ofContext(context);
  return switch (coverageOf(title)) {
    Coverage.complete => (
      icon: Icons.check_circle_outline,
      tone: colors.downloaded,
      word: strings.browseCoverageComplete,
    ),
    Coverage.missing => (
      icon: Icons.error_outline,
      tone: colors.missing,
      word: strings.browseWordMissing(title.missingCount),
    ),
    Coverage.noFiles => (
      icon: Icons.folder_off_outlined,
      tone: colors.unmonitored,
      word: strings.browseNoEpisodeFiles,
    ),
    Coverage.noProfile => (
      icon: Icons.block,
      tone: colors.needsAttention,
      word: strings.browseCoverageNoProfile,
    ),
  };
}

class BrowseBoard extends ConsumerStatefulWidget {
  const BrowseBoard({
    required this.listKey,
    required this.emptyMessage,
    required this.onOpen,
    super.key,
  });

  final ListKey listKey;

  final String emptyMessage;

  final ValueChanged<SubtitleMedia> onOpen;

  @override
  ConsumerState<BrowseBoard> createState() => _BrowseBoardState();
}

class _BrowseBoardState extends ConsumerState<BrowseBoard> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final key = widget.listKey;
    final provider = titlesProvider(key);
    final controller = ref.read(provider.notifier);
    final view = ref.watch(browseViewProvider(key));
    final viewController = ref.read(browseViewProvider(key).notifier);
    final profiles = ref.watch(languageProfilesProvider(key.source));
    void refresh() => unawaited(controller.reload());
    return RefreshIndicator(
      onRefresh: controller.reload,
      child: StateScaffold<Pages<SubtitleTitle>>(
        state: ref.watch(provider),
        onRetry: refresh,
        isEmpty: (pages) => pages.items.isEmpty && !pages.hasMore,
        emptyMessage: widget.emptyMessage,
        builder: (context, pages, {required isStale}) {
          final titles = arrangeTitles(
            pages.items,
            sort: view.sort,
            coverage: view.coverage,
            name: _name.text,
          );
          final series = key.type == SubtitleMediaType.episode;
          return LayoutBuilder(
            builder: (context, constraints) => ListView.separated(
              key: PageStorageKey('browse ${key.type.name}'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: screenMargin(constraints.maxWidth),
                vertical: 8,
              ),
              itemCount: titles.length + 2,
              separatorBuilder: (context, index) =>
                  SizedBox(height: index == 0 ? 0 : 8),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _Header(
                    source: key.source,
                    pages: pages,
                    view: view,
                    series: series,
                    controller: _name,
                    shown: titles.length,
                    onCoverage: viewController.show,
                    onSort: viewController.sortBy,
                    onName: () => setState(() {}),
                    onRefresh: refresh,
                    onClear: () {
                      _name.clear();
                      viewController.show(null);
                      setState(() {});
                    },
                  );
                }
                if (index <= titles.length) {
                  return _Row(
                    titles[index - 1],
                    source: key.source,
                    profiles: profiles,
                    onOpen: widget.onOpen,
                  );
                }
                return PagedMore(
                  pages: pages,
                  onMore: isStale
                      ? null
                      : () => unawaited(controller.loadMore()),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.source,
    required this.pages,
    required this.view,
    required this.series,
    required this.controller,
    required this.shown,
    required this.onCoverage,
    required this.onSort,
    required this.onName,
    required this.onRefresh,
    required this.onClear,
  });

  final BazarrSource source;

  final Pages<SubtitleTitle> pages;

  final BrowseView view;

  final bool series;

  final TextEditingController controller;

  final int shown;

  final ValueChanged<Coverage?> onCoverage;

  final ValueChanged<BrowseSort> onSort;

  final VoidCallback onName;

  final VoidCallback onRefresh;

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final total = pages.total;
    final loaded = pages.items.length;
    final totalText = switch (total) {
      final total? when total > loaded => strings.browseTotalShown(
        loaded,
        total,
      ),
      final total? => strings.browseTotalAll(total),
      null => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PosterHint(source: source),
        _Summary(
          titles: pages.items,
          total: total,
          series: series,
          selected: view.coverage,
          onSelected: onCoverage,
        ),
        if (totalText != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(totalText),
          ),
        if (total != null && total > loaded) Text(strings.browseLoadedNote),
        _SortChoice(selected: view.sort, series: series, onSelected: onSort),
        _NameBox(controller: controller, onChanged: onName),
        TextButton.icon(
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh),
          label: Text(strings.refresh),
        ),
        if (shown == 0 && loaded > 0)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(liveRegion: true, child: Text(strings.browseNoMatch)),
              TextButton(
                onPressed: onClear,
                child: Text(strings.browseShowEvery),
              ),
            ],
          ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.titles,
    required this.total,
    required this.series,
    required this.selected,
    required this.onSelected,
  });

  final List<SubtitleTitle> titles;

  final int? total;

  final bool series;

  final Coverage? selected;

  final ValueChanged<Coverage?> onSelected;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = ItemStateColors.ofContext(context);
    final counts = {for (final value in Coverage.values) value: 0};
    for (final title in titles) {
      counts.update(coverageOf(title), (count) => count + 1);
    }
    Widget chip({
      required Coverage? coverage,
      required IconData icon,
      required StateTone? tone,
      required String label,
      required String word,
      required int count,
    }) {
      final isSelected = selected == coverage;
      final partial = total != null && total! > titles.length;
      final spoken = partial
          ? strings.browseSummaryLabelLoaded(word, count, titles.length)
          : strings.browseSummaryLabel(word, count);
      final base = ChipTheme.of(context);
      return ChipTheme(
        data: base.copyWith(
          backgroundColor: tone?.container,
          selectedColor: tone?.container,
          side: BorderSide(
            color: tone?.accent ?? theme.colorScheme.outline,
            width: isSelected ? 2.5 : 1,
          ),
          labelStyle: theme.textTheme.labelLarge?.copyWith(
            color: tone?.onContainer,
            fontWeight: isSelected ? FontWeight.bold : null,
          ),
        ),
        child: WrappingChip.filter(
          label: label,
          semanticsLabel: spoken,
          tooltip: partial ? spoken : null,
          selected: isSelected,
          avatar: Icon(icon, color: tone?.accent),
          onSelected: (_) => onSelected(isSelected ? null : coverage),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          chip(
            coverage: null,
            icon: Icons.list_alt,
            tone: null,
            label: strings.browseSummaryAll(titles.length),
            word: strings.browseWordAll,
            count: titles.length,
          ),
          chip(
            coverage: Coverage.complete,
            icon: Icons.check_circle_outline,
            tone: colors.downloaded,
            label: strings.browseSummaryComplete(counts[Coverage.complete]!),
            word: strings.browseCoverageComplete,
            count: counts[Coverage.complete]!,
          ),
          chip(
            coverage: Coverage.missing,
            icon: Icons.error_outline,
            tone: colors.missing,
            label: strings.browseSummaryMissing(counts[Coverage.missing]!),
            word: strings.browseCoverageMissing,
            count: counts[Coverage.missing]!,
          ),
          if (series)
            chip(
              coverage: Coverage.noFiles,
              icon: Icons.folder_off_outlined,
              tone: colors.unmonitored,
              label: strings.browseSummaryNoFiles(counts[Coverage.noFiles]!),
              word: strings.browseNoEpisodeFiles,
              count: counts[Coverage.noFiles]!,
            ),
          chip(
            coverage: Coverage.noProfile,
            icon: Icons.block,
            tone: colors.needsAttention,
            label: strings.browseSummaryNoProfile(counts[Coverage.noProfile]!),
            word: strings.browseCoverageNoProfile,
            count: counts[Coverage.noProfile]!,
          ),
        ],
      ),
    );
  }
}

class _SortChoice extends StatelessWidget {
  const _SortChoice({
    required this.selected,
    required this.series,
    required this.onSelected,
  });

  final BrowseSort selected;

  final bool series;

  final ValueChanged<BrowseSort> onSelected;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final labels = {
      BrowseSort.name: strings.browseSortName,
      BrowseSort.missing: strings.browseSortMissing,
      if (series) BrowseSort.aired: strings.browseSortAired,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            strings.browseSortTitle,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          for (final MapEntry(:key, :value) in labels.entries)
            WrappingChip.choice(
              label: value,
              selected: selected == key,
              onSelected: (_) => onSelected(key),
            ),
        ],
      ),
    );
  }
}

class _NameBox extends StatelessWidget {
  const _NameBox({required this.controller, required this.onChanged});

  final TextEditingController controller;

  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: controller,
        onChanged: (_) => onChanged(),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          labelText: strings.browseFind,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: strings.browseFindClear,
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    controller.clear();
                    onChanged();
                  },
                ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(
    this.title, {
    required this.source,
    required this.profiles,
    required this.onOpen,
  });

  final SubtitleTitle title;

  final BazarrSource source;

  final ViewState<List<LanguageProfile>> profiles;

  final ValueChanged<SubtitleMedia> onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final look = _look(context, strings, title);
    final tone = look.tone;
    final base = serverText(title.title) ?? strings.untitled;
    final name = switch (title.year) {
      final year? => strings.titleWithYear(base, '$year'),
      null => base,
    };
    final series = title.media.kind == SubtitleKind.series;
    final files = title.episodeFileCount;
    final covered = files == null
        ? null
        : (files - title.missingCount).clamp(0, files);
    final aired = title.lastAired == null
        ? null
        : DateTime.tryParse(title.lastAired!);
    final facts = <(IconData, String)>[
      if (coverageOf(title) == Coverage.noProfile)
        (Icons.info_outline, strings.browseNoProfileFact),
      if (profileFactOf(strings, title, profiles) case final fact?)
        (Icons.translate, fact),
      if (!series && title.missing.isNotEmpty)
        (
          Icons.subtitles_off_outlined,
          strings.missingLanguages(languageList(strings, title.missing)),
        ),
      if (series && files != null && coverageOf(title) != Coverage.noFiles)
        (
          Icons.video_library_outlined,
          files == 0
              ? strings.browseNoEpisodeFiles
              : strings.browseEpisodesCovered(covered!, files),
        ),
      if (title.monitored == false)
        (Icons.bookmark_border, strings.browseNotMonitored),
      if (series && aired != null)
        (Icons.event, strings.browseLastAired(formatDay(context, aired))),
    ];
    final label = strings.browseRowLabel(
      look.word,
      name,
      facts.map((fact) => fact.$2).join(', '),
    );
    final onTone = theme.textTheme.bodyMedium?.copyWith(
      color: tone.onContainer,
    );
    return Material(
      color: tone.container,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: StateAccent.toned(
        tone: tone,
        child: Semantics(
          container: true,
          button: true,
          label: label,
          onTap: () => onOpen(title.media),
          child: ExcludeSemantics(
            child: InkWell(
              onTap: () => onOpen(title.media),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: StateAccent.barWidth + 12,
                  end: 12,
                  top: 12,
                  bottom: 12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PosterThumb(
                      source: source,
                      image: title.poster,
                      title: base,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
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
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                color: tone.onContainer,
                              ),
                            ],
                          ),
                          if (series && files != null && files > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: LinearProgressIndicator(
                                value: covered! / files,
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
                          if (facts.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Wrap(
                                spacing: 12,
                                runSpacing: 4,
                                children: [
                                  for (final (icon, text) in facts)
                                    _Fact(icon: icon, text: text, tone: tone),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text, required this.tone});

  final IconData icon;

  final String text;

  final StateTone tone;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        icon,
        size: MediaQuery.textScalerOf(context).scale(16),
        color: tone.accent,
      ),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: tone.onContainer),
        ),
      ),
    ],
  );
}
