library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import '../models/poster_image.dart';
import 'bazarr_source.dart';
import 'labels.dart';
import 'list_controllers.dart';
import 'paged_list.dart';
import 'poster_thumb.dart';
import 'requests.dart';
import 'title_actions.dart';
import 'wanted_batch.dart';
import 'wanted_view.dart';

typedef _Look = ({IconData icon, StateTone tone, String word});

_Look _look(
  BuildContext context,
  BazarrLocalizations strings,
  SubtitleWant want,
) {
  final colors = ItemStateColors.ofContext(context);
  return switch (wantedKindOf(want)) {
    WantedKind.missing => (
      icon: Icons.error_outline,
      tone: colors.missing,
      word: strings.browseWordMissing(want.missing.length),
    ),
    WantedKind.extrasOnly => (
      icon: Icons.subtitles_off_outlined,
      tone: colors.partial,
      word: strings.wantedKindExtras,
    ),
    WantedKind.none => (
      icon: Icons.help_outline,
      tone: colors.unmonitored,
      word: strings.wantedKindNone,
    ),
  };
}

class WantedBoard extends ConsumerStatefulWidget {
  const WantedBoard({
    required this.listKey,
    required this.name,
    required this.emptyMessage,
    required this.onOpen,
    super.key,
  });

  final ListKey listKey;

  final String name;

  final String emptyMessage;

  final ValueChanged<SubtitleMedia> onOpen;

  @override
  ConsumerState<WantedBoard> createState() => _WantedBoardState();
}

class _WantedBoardState extends ConsumerState<WantedBoard> {
  var _selecting = false;
  final _selected = <SubtitleMedia>{};

  void _toggleSelecting() => setState(() {
    _selecting = !_selecting;
    _selected.clear();
  });

  void _toggle(SubtitleMedia media) => setState(() {
    if (!_selected.remove(media)) _selected.add(media);
  });

  List<SubtitleWant> _chosen(List<SubtitleWant> items) => [
    for (final want in items)
      if (_selected.contains(want.media)) want,
  ];

  Future<void> _searchAll(List<SubtitleWant> chosen) async {
    final sent = await searchSelected(
      context,
      ref,
      widget.listKey.source,
      widget.name,
      chosen,
    );
    if (sent && mounted) {
      setState(() {
        _selecting = false;
        _selected.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = widget.listKey;
    final provider = wantedProvider(key);
    final controller = ref.read(provider.notifier);
    final requests = ref.watch(requestsProvider);
    Future<void> reload() {
      final notes = ref.read(requestsProvider.notifier);
      final current = ref.read(provider);
      if (current is ViewData<Pages<SubtitleWant>>) {
        for (final want in current.value.items) {
          notes.forget(key.source, want.media);
        }
      }
      return controller.reload();
    }

    void refresh() => unawaited(reload());
    return RefreshIndicator(
      onRefresh: reload,
      child: StateScaffold<Pages<SubtitleWant>>(
        state: ref.watch(provider),
        onRetry: refresh,
        isEmpty: (pages) => pages.items.isEmpty && !pages.hasMore,
        emptyMessage: widget.emptyMessage,
        builder: (context, pages, {required isStale}) {
          final chosen = _chosen(pages.items);
          return LayoutBuilder(
            builder: (context, constraints) => ListView.separated(
              key: PageStorageKey('wanted ${key.type.name}'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: screenMargin(constraints.maxWidth),
                vertical: 8,
              ),
              itemCount: pages.items.length + 2,
              separatorBuilder: (context, index) =>
                  SizedBox(height: index == 0 ? 0 : 8),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _Header(
                    source: key.source,
                    pages: pages,
                    movies: key.type == SubtitleMediaType.movie,
                    selecting: _selecting,
                    chosen: chosen,
                    enabled: !isStale,
                    onSelect: _toggleSelecting,
                    onSearch: () => unawaited(_searchAll(chosen)),
                    onRefresh: refresh,
                  );
                }
                if (index <= pages.items.length) {
                  final want = pages.items[index - 1];
                  final picked = _selected.contains(want.media);
                  return _Row(
                    want: want,
                    request:
                        requests[(
                          instanceId: key.source.instanceId,
                          media: want.media,
                        )],
                    name: widget.name,
                    source: key.source,
                    selecting: _selecting,
                    selected: picked,
                    canToggle: picked || canAdd(chosen, want),
                    enabled: !isStale,
                    onOpen: widget.onOpen,
                    onToggle: () => _toggle(want.media),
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
    required this.movies,
    required this.selecting,
    required this.chosen,
    required this.enabled,
    required this.onSelect,
    required this.onSearch,
    required this.onRefresh,
  });

  final BazarrSource source;

  final Pages<SubtitleWant> pages;

  final bool movies;

  final bool selecting;

  final List<SubtitleWant> chosen;

  final bool enabled;

  final VoidCallback onSelect;

  final VoidCallback onSearch;

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final total = pages.total;
    final loaded = pages.items.length;
    final totalText = switch (total) {
      final total? when total > loaded => strings.wantedTotalShown(
        loaded,
        total,
      ),
      final total? =>
        movies
            ? strings.wantedTotalMovies(total)
            : strings.wantedTotalEpisodes(total),
      null => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PosterHint(source: source),
        if (totalText != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Semantics(
              header: true,
              child: Text(totalText, style: theme.textTheme.titleMedium),
            ),
          ),
        if (total != null && total > loaded)
          Text(
            movies
                ? strings.wantedTotalMovies(total)
                : strings.wantedTotalEpisodes(total),
          ),
        const SizedBox(height: 4),
        Text(strings.searchCostNote, style: theme.textTheme.bodySmall),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh),
              label: Text(strings.refresh),
            ),
            TextButton.icon(
              onPressed: enabled ? onSelect : null,
              icon: Icon(selecting ? Icons.close : Icons.checklist),
              label: Text(
                selecting ? strings.wantedSelectStop : strings.wantedSelect,
              ),
            ),
          ],
        ),
        if (selecting) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              strings.wantedSelectedCount(
                chosen.length,
                searchTitleLimit,
                requestCount(chosen),
              ),
            ),
          ),
          Text(
            strings.wantedSelectLimit(searchTitleLimit, searchRequestLimit),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.icon(
              onPressed: enabled && chosen.isNotEmpty ? onSearch : null,
              icon: const Icon(Icons.search),
              label: Text(strings.wantedSearchSelected),
            ),
          ),
        ],
      ],
    );
  }
}

class _Row extends ConsumerWidget {
  const _Row({
    required this.want,
    required this.request,
    required this.name,
    required this.source,
    required this.selecting,
    required this.selected,
    required this.canToggle,
    required this.enabled,
    required this.onOpen,
    required this.onToggle,
  });

  final SubtitleWant want;

  final RequestState? request;

  final String name;

  final BazarrSource source;

  final bool selecting;

  final bool selected;

  final bool canToggle;

  final bool enabled;

  final ValueChanged<SubtitleMedia> onOpen;

  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final look = _look(context, strings, want);
    final tone = look.tone;
    final title = serverText(want.title) ?? strings.untitled;
    final languages = want.missing.isEmpty
        ? null
        : strings.missingLanguages(languageList(strings, want.missing));
    final label = strings.browseRowLabel(look.word, title, languages ?? '');
    final onTone = theme.textTheme.bodyMedium?.copyWith(
      color: tone.onContainer,
    );
    final sending = request?.isBusy ?? false;
    final VoidCallback? tap = selecting
        ? (canToggle ? onToggle : null)
        : () => onOpen(want.media);
    final head = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PosterThumb(
          source: source,
          image: wantedPoster(want.media),
          title: title,
        ),
        const SizedBox(width: 12),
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
                style: onTone?.copyWith(fontWeight: FontWeight.bold),
              ),
              if (languages != null) Text(languages, style: onTone),
            ],
          ),
        ),
        if (selecting)
          Checkbox(value: selected, onChanged: null)
        else
          Icon(Icons.chevron_right, color: tone.onContainer),
      ],
    );
    return Material(
      color: tone.container,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: StateAccent.toned(
        tone: tone,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: StateAccent.barWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                container: true,
                button: !selecting,
                checked: selecting ? selected : null,
                enabled: selecting ? canToggle : null,
                label: selecting ? strings.wantedSelectRow(label) : label,
                onTap: tap,
                child: ExcludeSemantics(
                  child: InkWell(
                    onTap: tap,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: head,
                    ),
                  ),
                ),
              ),
              if (request != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: 12,
                    end: 12,
                    bottom: 8,
                  ),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(switch (request!) {
                      RequestState.sending => strings.sending(name),
                      RequestState.deleting => strings.deleting(name),
                      RequestState.sent => strings.sentNote(name),
                      RequestState.unknown => strings.unknownNote(name),
                    }, style: onTone),
                  ),
                ),
              if (!selecting && want.missing.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: 8,
                    end: 8,
                    bottom: 8,
                  ),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final language in want.missing)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: tone.onContainer,
                          ),
                          onPressed: enabled && !sending
                              ? () => unawaited(
                                  searchWanted(
                                    context,
                                    ref,
                                    (source: source, media: want.media),
                                    name,
                                    title,
                                    language,
                                  ),
                                )
                              : null,
                          icon: const Icon(Icons.search),
                          label: Text(
                            strings.wantedSearchLanguage(
                              languageLabel(strings, language),
                            ),
                            semanticsLabel: strings.wantedSearchFor(
                              languageLabel(strings, language),
                              title,
                            ),
                          ),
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
