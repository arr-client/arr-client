library;

import 'dart:async';

import 'package:core/core.dart' show TorrentLibraryHost;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/torrent_detail_reader.dart';
import '../adapters/torrent_feed.dart';
import '../l10n/generated/qbittorrent_localizations.dart';
import '../models/torrent.dart';
import 'torrent_controllers.dart';
import 'torrent_detail_card.dart';
import 'torrent_detail_controllers.dart';
import 'torrent_detail_parts.dart';
import 'torrent_look.dart';

class TorrentDetailScreen extends ConsumerWidget {
  const TorrentDetailScreen({
    required this.reader,
    required this.feed,
    required this.hash,
    super.key,
  });

  final TorrentDetailReader reader;

  final TorrentFeed feed;

  final String hash;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = QbittorrentLocalizations.of(context);
    final key = PartKey(reader, hash);
    final header = TorrentHeader(feed: feed, hash: hash);
    Future<bool> poll(TabController tabs) async {
      final answers = await Future.wait([
        ref.read(torrentListProvider(feed).notifier).poll(),
        ?_part(ref, key, tabs.index)?.call(),
      ]);
      return !answers.contains(false);
    }

    return DefaultTabController(
      length: 3,
      child: Builder(
        builder: (context) {
          final tabs = DefaultTabController.of(context);
          return _ReadOnArrival(
            controller: tabs,
            onArrive: (index) => unawaited(_part(ref, key, index)?.call()),
            child: VisiblePoller(
              poll: () => poll(tabs),
              child: Scaffold(
                appBar: AppBar(
                  title: Text(strings.torrentDetailTitle),
                  bottom: TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: [
                      Tab(text: strings.torrentDetailTabDetails),
                      Tab(text: strings.torrentDetailTabFiles),
                      Tab(text: strings.torrentDetailTabTrackers),
                    ],
                  ),
                ),
                body: TabBarView(
                  children: [
                    DetailsTab(partKey: key, header: header),
                    FilesTab(partKey: key, header: header),
                    TrackersTab(partKey: key, header: header),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  static Future<bool> Function()? _part(
    WidgetRef ref,
    PartKey key,
    int index,
  ) => switch (index) {
    0 when ref.read(torrentDetailsProvider(key).exists) =>
      () => ref.read(torrentDetailsProvider(key).notifier).reload(quiet: true),
    1 when ref.read(torrentFilesProvider(key).exists) =>
      () => ref.read(torrentFilesProvider(key).notifier).reload(quiet: true),
    2 when ref.read(torrentTrackersProvider(key).exists) =>
      () => ref.read(torrentTrackersProvider(key).notifier).reload(quiet: true),
    _ => null,
  };
}

class _ReadOnArrival extends StatefulWidget {
  const _ReadOnArrival({
    required this.controller,
    required this.onArrive,
    required this.child,
  });

  final TabController controller;

  final void Function(int index) onArrive;

  final Widget child;

  @override
  State<_ReadOnArrival> createState() => _ReadOnArrivalState();
}

class _ReadOnArrivalState extends State<_ReadOnArrival> {
  late int _index = widget.controller.index;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  void _changed() {
    final index = widget.controller.index;
    if (index == _index || widget.controller.indexIsChanging) return;
    _index = index;
    widget.onArrive(index);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class TorrentHeader extends ConsumerWidget {
  const TorrentHeader({required this.feed, required this.hash, super.key});

  final TorrentFeed feed;

  final String hash;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = QbittorrentLocalizations.of(context);
    final state = ref.watch(torrentListProvider(feed));
    final snapshot = switch (state) {
      ViewData(:final value) => value,
      _ => feed.last,
    };
    Torrent? torrent;
    for (final candidate in snapshot?.items ?? const <Torrent>[]) {
      if (candidate.hash == hash) {
        torrent = candidate;
        break;
      }
    }
    if (torrent == null) return const SizedBox.shrink();
    final look = lookOf(context, strings, torrent);
    final tone = look.tone;
    final name = serverText(torrent.name) ?? strings.torrentUntitled;
    final percent = strings.torrentPercent((torrent.progress * 100).floor());
    final theme = Theme.of(context);
    final reason = serverText(torrent.error);
    final hashes = torrent.hashes;
    final labels = <(IconData, String)>[
      if (serverText(torrent.category) case final category?)
        (Icons.folder_outlined, strings.torrentFactCategory(category)),
      for (final tag in torrent.tags)
        if (serverText(tag) case final text?)
          (Icons.sell_outlined, strings.torrentFactTag(text)),
    ];
    final card = ToneCard(
      tone: tone,
      spoken: strings.torrentRowLabel(
        look.word,
        name,
        [
          percent,
          for (final label in labels) label.$2,
          if (reason != null) strings.torrentErrorReason(reason),
        ].join(', '),
      ),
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
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: tone.onContainer,
                      ),
                    ),
                    Text(
                      look.word,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: tone.onContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(
                  child: LinearProgressIndicator(
                    value: torrent.progress,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                    color: tone.accent,
                    backgroundColor: tone.onContainer.withValues(alpha: 0.25),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  percent,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: tone.onContainer,
                  ),
                ),
              ],
            ),
          ),
          if (labels.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  for (final (icon, text) in labels)
                    ToneFact(icon: icon, text: text, tone: tone),
                ],
              ),
            ),
          if (reason != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                strings.torrentErrorReason(reason),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: tone.onContainer,
                ),
              ),
            ),
        ],
      ),
    );
    return TorrentLibraryHost(
      builder: (context, library) {
        final line = library.line(context, hashes);
        if (line == null) return card;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            card,
            Padding(padding: const EdgeInsets.only(bottom: 8), child: line),
          ],
        );
      },
    );
  }
}
