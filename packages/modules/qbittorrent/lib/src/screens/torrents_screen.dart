library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/torrent_feed.dart';
import '../l10n/generated/qbittorrent_localizations.dart';
import '../models/torrent.dart';
import '../models/torrent_store.dart';
import '../models/torrent_view.dart';
import '../torrent_route.dart';
import 'torrent_controllers.dart';
import 'torrent_row.dart';

class TorrentsScreen extends StatelessWidget {
  const TorrentsScreen({
    required this.feed,
    required this.name,
    required this.instanceId,
    super.key,
  });

  final TorrentFeed feed;

  final String name;

  final String instanceId;

  @override
  Widget build(BuildContext context) {
    final strings = QbittorrentLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('${strings.torrentsTitle}: $name')),
      body: TorrentBoard(feed: feed, instanceId: instanceId),
    );
  }
}

class TorrentBoard extends ConsumerStatefulWidget {
  const TorrentBoard({required this.feed, required this.instanceId, super.key});

  final TorrentFeed feed;

  final String instanceId;

  @override
  ConsumerState<TorrentBoard> createState() => _TorrentBoardState();
}

class _TorrentBoardState extends ConsumerState<TorrentBoard> {
  final _name = TextEditingController();

  TorrentSnapshot? _arrangedFrom;
  TorrentView? _arrangedView;
  String? _arrangedName;
  List<Torrent> _arranged = const [];

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  List<Torrent> _arrange(TorrentSnapshot snapshot, TorrentView view) {
    if (_arrangedFrom?.version != snapshot.version ||
        _arrangedView != view ||
        _arrangedName != _name.text) {
      _arranged = arrangeTorrents(snapshot.items, view: view, name: _name.text);
      _arrangedFrom = snapshot;
      _arrangedView = view;
      _arrangedName = _name.text;
    }
    return _arranged;
  }

  @override
  Widget build(BuildContext context) => VisiblePoller(
    poll: ref.read(torrentListProvider(widget.feed).notifier).poll,
    child: Builder(builder: _board),
  );

  Widget _board(BuildContext context) {
    final strings = QbittorrentLocalizations.of(context);
    final feed = widget.feed;
    final controller = ref.read(torrentListProvider(feed).notifier);
    final view = ref.watch(torrentViewProvider(feed));
    final viewController = ref.read(torrentViewProvider(feed).notifier);
    Future<void> pull() async {
      final ok = await controller.retry();
      if (context.mounted) VisiblePoller.restart(context, ok: ok);
    }

    void refresh() => unawaited(pull());
    return RefreshIndicator(
      onRefresh: pull,
      child: StateScaffold<TorrentSnapshot>(
        state: ref.watch(torrentListProvider(feed)),
        onRetry: refresh,
        isEmpty: (snapshot) => snapshot.items.isEmpty,
        emptyMessage: strings.torrentsEmpty,
        builder: (context, snapshot, {required isStale}) {
          final torrents = _arrange(snapshot, view);
          return LayoutBuilder(
            builder: (context, constraints) => ListView.builder(
              key: const PageStorageKey('torrents'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: screenMargin(constraints.maxWidth),
                vertical: 8,
              ),
              itemCount: torrents.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _Header(
                    snapshot: snapshot,
                    view: view,
                    controller: _name,
                    shown: torrents.length,
                    viewController: viewController,
                    onName: () => setState(() {}),
                    onRefresh: refresh,
                    onClear: () {
                      _name.clear();
                      viewController.clearFilters();
                      setState(() {});
                    },
                  );
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TorrentRow(
                    torrents[index - 1],
                    key: ValueKey(torrents[index - 1].hash),
                    onTap: () => unawaited(
                      context.push<void>(
                        torrentRoute(
                          widget.instanceId,
                          torrents[index - 1].hash,
                        ).location,
                      ),
                    ),
                  ),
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
    required this.snapshot,
    required this.view,
    required this.controller,
    required this.shown,
    required this.viewController,
    required this.onName,
    required this.onRefresh,
    required this.onClear,
  });

  final TorrentSnapshot snapshot;

  final TorrentView view;

  final TextEditingController controller;

  final int shown;

  final TorrentViewController viewController;

  final VoidCallback onName;

  final VoidCallback onRefresh;

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final strings = QbittorrentLocalizations.of(context);
    final total = snapshot.items.length;
    final narrowed = view.filtered || controller.text.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Summary(
          snapshot: snapshot,
          selected: view.group,
          onSelected: viewController.showGroup,
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            narrowed
                ? strings.torrentsShown(shown, total)
                : strings.torrentsCount(total),
          ),
        ),
        _Choices(
          title: strings.torrentsSortTitle,
          children: [
            for (final sort in TorrentSort.values)
              WrappingChip.choice(
                label: switch (sort) {
                  TorrentSort.name => strings.torrentsSortName,
                  TorrentSort.added => strings.torrentsSortAdded,
                  TorrentSort.progress => strings.torrentsSortProgress,
                  TorrentSort.speed => strings.torrentsSortSpeed,
                  TorrentSort.size => strings.torrentsSortSize,
                  TorrentSort.timeLeft => strings.torrentsSortTimeLeft,
                  TorrentSort.ratio => strings.torrentsSortRatio,
                  TorrentSort.seeds => strings.torrentsSortSeeds,
                },
                selected: view.sort == sort,
                onSelected: (_) => viewController.sortBy(sort),
              ),
          ],
        ),
        if (snapshot.categories.isNotEmpty)
          _Choices(
            title: strings.torrentsCategoryTitle,
            children: [
              WrappingChip.choice(
                label: strings.torrentsAnyCategory,
                selected: view.category == null,
                onSelected: (_) => viewController.showCategory(null),
              ),
              for (final category in snapshot.categories)
                WrappingChip.choice(
                  label: serverText(category) ?? category,
                  selected: view.category == category,
                  onSelected: (_) => viewController.showCategory(category),
                ),
            ],
          ),
        if (snapshot.tags.isNotEmpty)
          _Choices(
            title: strings.torrentsTagTitle,
            children: [
              WrappingChip.choice(
                label: strings.torrentsAnyTag,
                selected: view.tag == null,
                onSelected: (_) => viewController.showTag(null),
              ),
              for (final tag in snapshot.tags)
                WrappingChip.choice(
                  label: serverText(tag) ?? tag,
                  selected: view.tag == tag,
                  onSelected: (_) => viewController.showTag(tag),
                ),
            ],
          ),
        _NameBox(controller: controller, onChanged: onName),
        TextButton.icon(
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh),
          label: Text(strings.torrentsRefresh),
        ),
        if (shown == 0 && total > 0)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(liveRegion: true, child: Text(strings.torrentsNoMatch)),
              TextButton(
                onPressed: onClear,
                child: Text(strings.torrentsShowEvery),
              ),
            ],
          ),
      ],
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices({required this.title, required this.children});

  final String title;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        ...children,
      ],
    ),
  );
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.snapshot,
    required this.selected,
    required this.onSelected,
  });

  final TorrentSnapshot snapshot;

  final TorrentGroup? selected;

  final ValueChanged<TorrentGroup?> onSelected;

  @override
  Widget build(BuildContext context) {
    final strings = QbittorrentLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = ItemStateColors.ofContext(context);
    Widget chip({
      required TorrentGroup? group,
      required IconData icon,
      required StateTone? tone,
      required String label,
      required String word,
      required int count,
    }) {
      final isSelected = selected == group;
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
          semanticsLabel: strings.torrentsSummaryLabel(word, count),
          selected: isSelected,
          avatar: Icon(icon, color: tone?.accent),
          onSelected: (_) => onSelected(isSelected ? null : group),
        ),
      );
    }

    int count(TorrentGroup group) => group == TorrentGroup.seeding
        ? snapshot.seedingCount
        : snapshot.counts[group] ?? 0;
    final total = snapshot.items.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          chip(
            group: null,
            icon: Icons.list_alt,
            tone: null,
            label: strings.torrentsGroupAll(total),
            word: strings.torrentsWordAll,
            count: total,
          ),
          chip(
            group: TorrentGroup.downloading,
            icon: Icons.downloading,
            tone: colors.downloading,
            label: strings.torrentsGroupDownloading(
              count(TorrentGroup.downloading),
            ),
            word: strings.torrentsWordDownloading,
            count: count(TorrentGroup.downloading),
          ),
          chip(
            group: TorrentGroup.completed,
            icon: Icons.check_circle_outline,
            tone: colors.downloaded,
            label: strings.torrentsGroupCompleted(
              count(TorrentGroup.completed),
            ),
            word: strings.torrentsWordCompleted,
            count: count(TorrentGroup.completed),
          ),
          chip(
            group: TorrentGroup.seeding,
            icon: Icons.upload,
            tone: colors.downloaded,
            label: strings.torrentsGroupSeeding(count(TorrentGroup.seeding)),
            word: strings.torrentsWordSeeding,
            count: count(TorrentGroup.seeding),
          ),
          chip(
            group: TorrentGroup.paused,
            icon: Icons.pause_circle_outline,
            tone: colors.needsAttention,
            label: strings.torrentsGroupPaused(count(TorrentGroup.paused)),
            word: strings.torrentsWordPaused,
            count: count(TorrentGroup.paused),
          ),
          chip(
            group: TorrentGroup.stalled,
            icon: Icons.hourglass_empty,
            tone: colors.needsAttention,
            label: strings.torrentsGroupStalled(count(TorrentGroup.stalled)),
            word: strings.torrentsWordStalled,
            count: count(TorrentGroup.stalled),
          ),
          chip(
            group: TorrentGroup.error,
            icon: Icons.error_outline,
            tone: colors.missing,
            label: strings.torrentsGroupError(count(TorrentGroup.error)),
            word: strings.torrentsWordError,
            count: count(TorrentGroup.error),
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
    final strings = QbittorrentLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: controller,
        onChanged: (_) => onChanged(),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          labelText: strings.torrentsFind,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: strings.torrentsFindClear,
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
