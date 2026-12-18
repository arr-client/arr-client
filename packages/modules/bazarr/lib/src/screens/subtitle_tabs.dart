library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import '../models/poster_image.dart';
import '../subtitles_route.dart';
import 'bazarr_source.dart';
import 'blacklist_actions.dart';
import 'browse_board.dart';
import 'history_event_tile.dart';
import 'history_filter.dart';
import 'history_stats_strip.dart';
import 'labels.dart';
import 'list_controllers.dart';
import 'paged_list.dart';
import 'poster_thumb.dart';
import 'read_controllers.dart';
import 'wanted_board.dart';

enum SubtitleTab { wanted, history, blacklist, browse }

class SubtitleTabView extends ConsumerStatefulWidget {
  const SubtitleTabView({
    required this.source,
    required this.name,
    required this.tab,
    super.key,
  });

  final BazarrSource source;

  final String name;

  final SubtitleTab tab;

  @override
  ConsumerState<SubtitleTabView> createState() => _SubtitleTabViewState();
}

class _SubtitleTabViewState extends ConsumerState<SubtitleTabView>
    with AutomaticKeepAliveClientMixin {
  var _type = SubtitleMediaType.movie;
  var _filter = const SubtitleHistoryFilter();

  @override
  bool get wantKeepAlive => true;

  void _open(SubtitleMedia media) => unawaited(
    context.push<void>(mediaRoute(widget.source.instanceId, media).location),
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final strings = BazarrLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: screenMargin(constraints.maxWidth),
              vertical: 4,
            ),
            child: Wrap(
              spacing: 8,
              children: [
                for (final type in [
                  SubtitleMediaType.movie,
                  SubtitleMediaType.episode,
                ])
                  WrappingChip.choice(
                    label: switch (type) {
                      SubtitleMediaType.movie => strings.movies,
                      SubtitleMediaType.episode
                          when widget.tab == SubtitleTab.browse =>
                        strings.series,
                      SubtitleMediaType.episode => strings.episodes,
                    },
                    selected: _type == type,
                    onSelected: (_) => setState(() {
                      _type = type;
                      _filter = const SubtitleHistoryFilter();
                    }),
                  ),
              ],
            ),
          ),
          Expanded(child: _list(strings)),
        ],
      ),
    );
  }

  Widget _list(BazarrLocalizations strings) {
    final key = (source: widget.source, type: _type);
    final storageKey = '${widget.tab.name} ${_type.name}';
    final movies = _type == SubtitleMediaType.movie;
    switch (widget.tab) {
      case SubtitleTab.wanted:
        return WantedBoard(
          key: ValueKey(key),
          listKey: key,
          name: widget.name,
          emptyMessage: movies
              ? strings.wantedNoMovies
              : strings.wantedNoEpisodes,
          onOpen: _open,
        );
      case SubtitleTab.history:
        final provider = historyProvider(key);
        final state = ref.watch(provider);
        ref.watch(historyStatsProvider(widget.source));
        final events = switch (state) {
          ViewData(:final value) => value.items,
          _ => const <SubtitleHistoryEvent>[],
        };
        final shown = switch (state) {
          ViewData(:final value, :final staleness) when !_filter.isEmpty =>
            ViewData(
              Pages(
                items: filtered(strings, _filter, value.items),
                pages: value.pages,
                hasMore: value.hasMore,
                loadingMore: value.loadingMore,
                moreFailure: value.moreFailure,
              ),
              staleness: staleness,
            ),
          _ => state,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (events.isNotEmpty)
              LayoutBuilder(
                builder: (context, constraints) => ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height / 3,
                  ),
                  child: SingleChildScrollView(
                    primary: false,
                    padding: EdgeInsets.symmetric(
                      horizontal: screenMargin(constraints.maxWidth),
                    ),
                    child: SubtitleHistoryFilterBar(
                      events: events,
                      filter: _filter,
                      onChanged: (changed) => setState(() => _filter = changed),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: PagedList<SubtitleHistoryEvent>(
                state: shown,
                controller: ref.read(provider.notifier),
                storageKey: storageKey,
                days: DayGrouping<SubtitleHistoryEvent>(
                  dateOf: (event) => event.when,
                  flagged: (event) => event.blacklisted,
                  flaggedText: strings.historyDayBlacklisted,
                ),
                header: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PosterHint(source: widget.source),
                    HistoryStatsStrip(source: widget.source),
                  ],
                ),
                onRefresh: () => unawaited(
                  ref
                      .read(historyStatsProvider(widget.source).notifier)
                      .reload(),
                ),
                emptyMessage: !_filter.isEmpty
                    ? strings.historyFilterNone
                    : movies
                    ? strings.historyNoMovies
                    : strings.historyNoEpisodes,
                note: switch (state) {
                  ViewData(:final value)
                      when !_filter.isEmpty && value.hasMore =>
                    events.any((event) => _filter.matches(strings, event))
                        ? strings.historyFilterPartial
                        : strings.historyFilterNoneMore,
                  _ => null,
                },
                row: (event) => HistoryEventTile(
                  event: event,
                  source: widget.source,
                  byDay: true,
                  onTap: () => _open(event.mediaRef),
                  onBlacklist:
                      canBlacklist(event) && isCurrentSource(event, events)
                      ? () => unawaited(
                          blacklistSubtitle(
                            context,
                            ref,
                            (source: widget.source, media: event.mediaRef),
                            widget.name,
                            event,
                            reload: () =>
                                unawaited(ref.read(provider.notifier).reload()),
                          ),
                        )
                      : null,
                ),
              ),
            ),
          ],
        );
      case SubtitleTab.blacklist:
        final provider = blacklistProvider(key);
        return PagedList<SubtitleBlacklistEntry>(
          state: ref.watch(provider),
          controller: ref.read(provider.notifier),
          storageKey: storageKey,
          emptyMessage: movies
              ? strings.blacklistNoMovies
              : strings.blacklistNoEpisodes,
          note: strings.blacklistNote,
          header: PosterHint(source: widget.source),
          row: (entry) => _Row(
            title: entry.title,
            lines: [
              strings.historyLanguage(languageLabel(strings, entry.language)),
              if (serverText(entry.provider) case final provider?)
                strings.provider(provider),
              ?serverText(entry.whenText),
            ],
            leading: PosterThumb(
              source: widget.source,
              image: wantedPoster(entry.mediaRef),
              title: serverText(entry.title) ?? strings.untitled,
            ),
            onTap: () => _open(entry.mediaRef),
            action: canUnblacklist(entry)
                ? TextButton.icon(
                    onPressed: () => unawaited(
                      unblacklistSubtitle(
                        context,
                        ref,
                        key,
                        widget.name,
                        entry,
                      ),
                    ),
                    icon: const Icon(Icons.playlist_remove),
                    label: Text(
                      strings.blacklistRemoveButton,
                      semanticsLabel: strings.blacklistRemoveFor(
                        languageLabel(strings, entry.language),
                        serverText(entry.title) ?? strings.untitled,
                      ),
                    ),
                  )
                : null,
          ),
        );
      case SubtitleTab.browse:
        return BrowseBoard(
          listKey: key,
          emptyMessage: movies
              ? strings.browseNoMovies
              : strings.browseNoSeries,
          onOpen: _open,
        );
    }
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.lines,
    required this.onTap,
    this.leading,
    this.action,
  });

  final Widget? leading;

  final Widget? action;

  final String title;
  final List<String> lines;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tile = ListTile(
      contentPadding: EdgeInsets.zero,
      leading: leading,
      title: Text(
        serverText(title) ?? BazarrLocalizations.of(context).untitled,
      ),
      subtitle: lines.isEmpty ? null : Text(lines.join('\n')),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
    final action = this.action;
    if (action == null) return tile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        tile,
        Align(alignment: AlignmentDirectional.centerStart, child: action),
      ],
    );
  }
}
