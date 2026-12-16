import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import 'indexer_figures.dart';
import 'indexers_view.dart';
import 'prowlarr_source.dart';
import 'search_controller.dart';
import 'setup_controller.dart';

class IndexersTab extends ConsumerStatefulWidget {
  const IndexersTab({
    required this.source,
    required this.onHistory,
    required this.onSearch,
    this.only,
    super.key,
  });

  final ProwlarrSource source;

  final ValueChanged<Indexer> onHistory;

  final ValueChanged<Indexer> onSearch;

  final int? only;

  @override
  ConsumerState<IndexersTab> createState() => _IndexersTabState();
}

class _IndexersTabState extends ConsumerState<IndexersTab> {
  late int? _only = widget.only;
  final _name = TextEditingController();

  @override
  void didUpdateWidget(IndexersTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.only != oldWidget.only) _only = widget.only;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    final onHistory = widget.onHistory;
    final strings = ProwlarrLocalizations.of(context);
    final provider = indexersProvider(source);
    final view = ref.watch(indexersViewProvider(source));
    final figuresProvider = indexerFiguresProvider(source);
    final read = ref.watch(figuresProvider);
    final answer = read.value;
    final figures = switch (answer) {
      Ok(:final value) => value,
      _ => null,
    };
    final figuresUnread = answer is Err;
    void readFigures() => ref.invalidate(figuresProvider);
    Future<void> refresh() {
      readFigures();
      return ref.read(provider.notifier).refresh();
    }

    final tagLabels = <int, List<String>>{};
    if (ref.watch(tagsProvider(widget.source)) case ViewData(:final value)) {
      for (final tag in value) {
        if (serverText(tag.label) case final label?) {
          for (final id in tag.indexerIds) {
            (tagLabels[id] ??= []).add(label);
          }
        }
      }
    }
    return RefreshIndicator(
      onRefresh: refresh,
      child: StateScaffold<List<Indexer>>(
        state: ref.watch(provider),
        onRetry: () => unawaited(refresh()),
        isEmpty: (indexers) => indexers.isEmpty,
        emptyMessage: strings.indexersNone,
        builder: (context, all, {required isStale}) {
          final now = DateTime.now();
          final single = _only != null;
          final indexers = single
              ? [
                  for (final indexer in all)
                    if (indexer.id == _only) indexer,
                ]
              : arrangeIndexers(
                  all,
                  sort: view.sort,
                  state: view.state,
                  name: _name.text,
                  now: now,
                );
          return LayoutBuilder(
            builder: (context, constraints) => ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: screenMargin(constraints.maxWidth),
                vertical: 8,
              ),
              itemCount: indexers.length + 1,
              separatorBuilder: (context, index) => const SizedBox(height: 8),
              itemBuilder: (context, index) => index == 0
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (single)
                          TextButton.icon(
                            onPressed: () => setState(() => _only = null),
                            icon: const Icon(Icons.clear_all),
                            label: Text(strings.indexersShowAll),
                          ),
                        if (all.any((indexer) => !indexer.failuresRead))
                          _StatusUnread(onRetry: () => unawaited(refresh())),
                        if (figuresUnread) FiguresUnread(onRetry: readFigures),
                        if (!single) ...[
                          _Summary(
                            all: all,
                            now: now,
                            selected: view.state,
                            onSelected: ref
                                .read(indexersViewProvider(source).notifier)
                                .show,
                          ),
                          _SortChoice(
                            selected: view.sort,
                            onSelected: ref
                                .read(indexersViewProvider(source).notifier)
                                .sortBy,
                          ),
                          _NameBox(
                            controller: _name,
                            onChanged: () => setState(() {}),
                          ),
                        ],
                        Text(strings.indexersNote),
                        TextButton.icon(
                          onPressed: () => unawaited(refresh()),
                          icon: const Icon(Icons.refresh),
                          label: Text(strings.indexersRefresh),
                        ),
                        if (indexers.isEmpty && !single)
                          _NoMatch(
                            onClear: () {
                              _name.clear();
                              ref
                                  .read(indexersViewProvider(source).notifier)
                                  .show(null);
                              setState(() {});
                            },
                          ),
                      ],
                    )
                  : _IndexerRow(
                      indexers[index - 1],
                      now: now,
                      tags: tagLabels[indexers[index - 1].id] ?? const [],
                      onHistory: onHistory,
                      onSearch: widget.onSearch,
                      figures: figures,
                    ),
            ),
          );
        },
      ),
    );
  }
}

typedef _StateLook = ({IconData icon, StateTone tone, String word});

_StateLook _look(
  BuildContext context,
  ProwlarrLocalizations strings,
  IndexerState state,
) {
  final colors = ItemStateColors.ofContext(context);
  return switch (state) {
    IndexerState.working => (
      icon: Icons.check_circle_outline,
      tone: colors.downloaded,
      word: strings.indexerOn,
    ),
    IndexerState.paused => (
      icon: Icons.pause_circle_outline,
      tone: colors.needsAttention,
      word: strings.indexerPausedWord,
    ),
    IndexerState.off => (
      icon: Icons.block,
      tone: colors.unmonitored,
      word: strings.indexerOff,
    ),
  };
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.all,
    required this.now,
    required this.selected,
    required this.onSelected,
  });

  final List<Indexer> all;

  final DateTime now;

  final IndexerState? selected;

  final ValueChanged<IndexerState?> onSelected;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final theme = Theme.of(context);
    final counts = {for (final state in IndexerState.values) state: 0};
    for (final indexer in all) {
      counts.update(indexerStateOf(indexer, now), (count) => count + 1);
    }
    Widget chip({
      required IndexerState? state,
      required IconData icon,
      required StateTone? tone,
      required String label,
      required String word,
      required int count,
    }) {
      final isSelected = selected == state;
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
          semanticsLabel: strings.indexersSummaryLabel(word, count),
          selected: isSelected,
          avatar: Icon(icon, color: tone?.accent),
          onSelected: (_) => onSelected(isSelected ? null : state),
        ),
      );
    }

    final working = _look(context, strings, IndexerState.working);
    final paused = _look(context, strings, IndexerState.paused);
    final off = _look(context, strings, IndexerState.off);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          chip(
            state: null,
            icon: Icons.list_alt,
            tone: null,
            label: strings.indexersSummaryAll(all.length),
            word: strings.indexersWordAll,
            count: all.length,
          ),
          chip(
            state: IndexerState.working,
            icon: working.icon,
            tone: working.tone,
            label: strings.indexersSummaryOn(counts[IndexerState.working]!),
            word: working.word,
            count: counts[IndexerState.working]!,
          ),
          chip(
            state: IndexerState.paused,
            icon: paused.icon,
            tone: paused.tone,
            label: strings.indexersSummaryPaused(counts[IndexerState.paused]!),
            word: paused.word,
            count: counts[IndexerState.paused]!,
          ),
          chip(
            state: IndexerState.off,
            icon: off.icon,
            tone: off.tone,
            label: strings.indexersSummaryOff(counts[IndexerState.off]!),
            word: off.word,
            count: counts[IndexerState.off]!,
          ),
        ],
      ),
    );
  }
}

class _SortChoice extends StatelessWidget {
  const _SortChoice({required this.selected, required this.onSelected});

  final IndexerSort selected;

  final ValueChanged<IndexerSort> onSelected;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final labels = {
      IndexerSort.name: strings.indexersSortName,
      IndexerSort.priority: strings.indexersSortPriority,
      IndexerSort.state: strings.indexersSortState,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            strings.indexersSortTitle,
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
    final strings = ProwlarrLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: controller,
        onChanged: (_) => onChanged(),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          labelText: strings.indexersFind,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: strings.indexersFindClear,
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

class _NoMatch extends StatelessWidget {
  const _NoMatch({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(liveRegion: true, child: Text(strings.indexersNoMatch)),
        TextButton(onPressed: onClear, child: Text(strings.indexersShowEvery)),
      ],
    );
  }
}

class _IndexerRow extends StatelessWidget {
  const _IndexerRow(
    this.indexer, {
    required this.now,
    required this.tags,
    required this.onHistory,
    required this.onSearch,
    required this.figures,
  });

  final Indexer indexer;

  final DateTime now;

  final List<String> tags;

  final ValueChanged<Indexer> onHistory;

  final ValueChanged<Indexer> onSearch;

  final IndexerFigures? figures;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final shared = UiLocalizations.of(context);
    final theme = Theme.of(context);
    final state = indexerStateOf(indexer, now);
    final look = _look(context, strings, state);
    final tone = look.tone;
    final until = indexer.failureUntil;
    final word = state == IndexerState.paused && until != null
        ? strings.indexerPaused(
            formatDay(context, until),
            formatTime(context, until),
          )
        : look.word;
    final name = serverText(indexer.name);
    final facts = <(IconData, String)>[
      switch (indexer.protocol) {
        DownloadProtocol.torrent => (Icons.swap_vert, shared.releaseTorrent),
        DownloadProtocol.usenet => (Icons.forum_outlined, shared.releaseUsenet),
        DownloadProtocol.unknown => (Icons.help_outline, ''),
      },
      switch (indexer.privacy) {
        IndexerPrivacy.public => (
          Icons.lock_open,
          strings.indexerPrivacyPublic,
        ),
        IndexerPrivacy.semiPrivate => (
          Icons.lock_clock,
          strings.indexerPrivacySemiPrivate,
        ),
        IndexerPrivacy.private => (Icons.lock, strings.indexerPrivacyPrivate),
        IndexerPrivacy.unknown => (Icons.help_outline, ''),
      },
      if (indexer.priority case final priority?)
        (Icons.low_priority, strings.indexerPriority(priority)),
      for (final content in IndexerContent.values)
        if (indexer.content.contains(content))
          switch (content) {
            IndexerContent.movies => (
              Icons.movie_outlined,
              strings.indexerContentMovies,
            ),
            IndexerContent.tv => (Icons.tv, strings.indexerContentTv),
            IndexerContent.audio => (
              Icons.music_note,
              strings.indexerContentAudio,
            ),
            IndexerContent.books => (
              Icons.menu_book_outlined,
              strings.indexerContentBooks,
            ),
          },
      if (tags.isNotEmpty)
        (Icons.sell_outlined, strings.applicationTags(tags.join(', '))),
    ].where((fact) => fact.$2.isNotEmpty).toList();
    final failed = indexer.lastFailure;
    final failure = failed == null
        ? null
        : strings.indexerLastFailure(
            formatDay(context, failed),
            formatTime(context, failed),
          );
    final known = figures;
    final stat = known?[indexer.id];
    final spoken = known == null
        ? const <String>[]
        : [
            strings.indexerFiguresPeriod(figuresDays),
            if (stat == null)
              strings.indexerFiguresNone
            else
              for (final line in figureLines(strings, stat)) line.text,
          ];
    final label = strings.indexerRowLabel(
      word,
      name ?? '',
      [for (final fact in facts) fact.$2, ?failure, ...spoken].join(', '),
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
        child: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: StateAccent.barWidth + 12,
            end: 12,
            top: 12,
            bottom: 4,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                container: true,
                label: label,
                child: ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StateBadge(
                            tone: tone,
                            icon: look.icon,
                            word: word,
                            announce: false,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (name != null)
                                  Text(
                                    name,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(color: tone.onContainer),
                                  ),
                                Text(
                                  word,
                                  style: onTone?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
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
                      if (failure != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(failure, style: onTone),
                        ),
                      if (known != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: IndexerFiguresView(stat: stat, tone: tone),
                        ),
                    ],
                  ),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Wrap(
                  children: [
                    TextButton.icon(
                      onPressed: () => onSearch(indexer),
                      icon: const Icon(Icons.search),
                      label: Text(strings.indexerSearchThis),
                    ),
                    TextButton.icon(
                      onPressed: () => onHistory(indexer),
                      icon: const Icon(Icons.history),
                      label: Text(strings.indexerHistory),
                    ),
                  ],
                ),
              ),
            ],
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

class _StatusUnread extends StatelessWidget {
  const _StatusUnread({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final tone = ItemStateColors.ofContext(context).needsAttention;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.warning_amber,
                size: MediaQuery.textScalerOf(context).scale(16),
                color: tone.accent,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(strings.indexersStatusUnread)),
            ],
          ),
        ),
        TextButton(
          onPressed: onRetry,
          child: Text(strings.indexersStatusRetry),
        ),
      ],
    );
  }
}
