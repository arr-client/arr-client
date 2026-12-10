library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import '../subtitles_route.dart';
import 'bazarr_source.dart';
import 'browse_board.dart';
import 'labels.dart';
import 'list_controllers.dart';
import 'paged_list.dart';

enum SubtitleTab { wanted, history, blacklist, browse }

class SubtitleTabView extends ConsumerStatefulWidget {
  const SubtitleTabView({required this.source, required this.tab, super.key});

  final BazarrSource source;

  final SubtitleTab tab;

  @override
  ConsumerState<SubtitleTabView> createState() => _SubtitleTabViewState();
}

class _SubtitleTabViewState extends ConsumerState<SubtitleTabView>
    with AutomaticKeepAliveClientMixin {
  var _type = SubtitleMediaType.movie;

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
                    onSelected: (_) => setState(() => _type = type),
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
        final provider = wantedProvider(key);
        return PagedList<SubtitleWant>(
          state: ref.watch(provider),
          controller: ref.read(provider.notifier),
          storageKey: storageKey,
          emptyMessage: movies
              ? strings.wantedNoMovies
              : strings.wantedNoEpisodes,
          row: (want) => _Row(
            title: want.title,
            lines: [
              if (want.missing.isNotEmpty)
                strings.missingLanguages(languageList(strings, want.missing)),
            ],
            onTap: () => _open(want.media),
          ),
        );
      case SubtitleTab.history:
        final provider = historyProvider(key);
        return PagedList<SubtitleHistoryEvent>(
          state: ref.watch(provider),
          controller: ref.read(provider.notifier),
          storageKey: storageKey,
          emptyMessage: movies
              ? strings.historyNoMovies
              : strings.historyNoEpisodes,
          row: (event) => _Row(
            title: event.title,
            lines: [
              ?serverText(event.action),
              strings.historyLanguage(languageLabel(strings, event.language)),
              if (serverText(event.provider) case final provider?)
                strings.provider(provider),
              if (serverText(event.score) case final score?)
                strings.score(score),
              ?serverText(event.whenText),
            ],
            onTap: () => _open(event.mediaRef),
          ),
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
          header: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(strings.blacklistNote),
          ),
          row: (entry) => _Row(
            title: entry.title,
            lines: [
              strings.historyLanguage(languageLabel(strings, entry.language)),
              if (serverText(entry.provider) case final provider?)
                strings.provider(provider),
              ?serverText(entry.whenText),
            ],
            leading: const Icon(Icons.block),
            onTap: () => _open(entry.mediaRef),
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
  });

  final Widget? leading;

  final String title;
  final List<String> lines;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: leading,
    title: Text(serverText(title) ?? BazarrLocalizations.of(context).untitled),
    subtitle: lines.isEmpty ? null : Text(lines.join('\n')),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}
