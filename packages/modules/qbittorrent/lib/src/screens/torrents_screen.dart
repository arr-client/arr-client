library;

import 'dart:async';

import 'package:core/core.dart' show TorrentLibrary, TorrentLibraryHost;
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
import 'speed_strip.dart';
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
  LibraryChoice? _choice;
  int? _countedSnapshot;
  TorrentLibrary? _countedLibrary;
  (int, int) _counts = (0, 0);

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

  (int, int) _countsOf(TorrentSnapshot snapshot, TorrentLibrary library) {
    if (_countedSnapshot != snapshot.version ||
        !identical(_countedLibrary, library)) {
      var inQueue = 0;
      var other = 0;
      if (library.complete) {
        for (final torrent in snapshot.items) {
          if (library.inQueue(torrent.hashes) ?? false) {
            inQueue++;
          } else {
            other++;
          }
        }
      }
      _counts = (inQueue, other);
      _countedSnapshot = snapshot.version;
      _countedLibrary = library;
    }
    return _counts;
  }

  @override
  Widget build(BuildContext context) => TorrentLibraryHost(
    builder: (context, library) => VisiblePoller(
      poll: ref.read(torrentListProvider(widget.feed).notifier).poll,
      child: Builder(builder: (context) => _board(context, library)),
    ),
  );

  Widget _board(BuildContext context, TorrentLibrary library) {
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
        isEmpty: (snapshot) =>
            snapshot.items.isEmpty && !snapshot.serverReported,
        emptyBuilder: (context, snapshot, {required isStale}) => EmptyState(
          icon: Icons.inbox_outlined,
          message: isStale ? strings.torrentsEmptyStale : strings.torrentsEmpty,
          note: isStale ? null : strings.torrentsEmptyNote,
        ),
        builder: (context, snapshot, {required isStale}) {
          if (snapshot.items.isEmpty) {
            return LayoutBuilder(
              builder: (context, constraints) => ListView(
                key: const PageStorageKey('torrents'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.symmetric(
                  horizontal: screenMargin(constraints.maxWidth),
                  vertical: 8,
                ),
                children: [
                  SpeedStrip(
                    server: snapshot.server,
                    fetchedAt: snapshot.fetchedAt,
                    stale: isStale,
                  ),
                  const SizedBox(height: 32),
                  const ExcludeSemantics(
                    child: Icon(Icons.inbox_outlined, size: 48),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isStale
                        ? strings.torrentsEmptyStale
                        : strings.torrentsEmpty,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  if (!isStale) ...[
                    const SizedBox(height: 8),
                    Text(
                      strings.torrentsEmptyNote,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ],
              ),
            );
          }
          final choice = library.complete ? _choice : null;
          final arranged = _arrange(snapshot, view);
          final torrents = choice == null
              ? arranged
              : [
                  for (final torrent in arranged)
                    if ((library.inQueue(torrent.hashes) ?? false) ==
                        (choice == LibraryChoice.inQueue))
                      torrent,
                ];
          final (inQueue, notInQueue) = _countsOf(snapshot, library);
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
                    stale: isStale,
                    view: view,
                    controller: _name,
                    shown: torrents.length,
                    viewController: viewController,
                    library: library,
                    choice: choice,
                    inQueue: inQueue,
                    notInQueue: notInQueue,
                    onChoice: (next) => setState(() => _choice = next),
                    onName: () => setState(() {}),
                    onRefresh: refresh,
                    onClear: () {
                      _name.clear();
                      viewController.clearFilters();
                      setState(() => _choice = null);
                    },
                  );
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TorrentRow(
                    torrents[index - 1],
                    key: ValueKey(torrents[index - 1].hash),
                    forLine: library.line(context, torrents[index - 1].hashes),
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
    required this.stale,
    required this.view,
    required this.controller,
    required this.shown,
    required this.viewController,
    required this.library,
    required this.choice,
    required this.inQueue,
    required this.notInQueue,
    required this.onChoice,
    required this.onName,
    required this.onRefresh,
    required this.onClear,
  });

  final TorrentLibrary library;

  final LibraryChoice? choice;

  final int inQueue;

  final int notInQueue;

  final ValueChanged<LibraryChoice?> onChoice;

  final TorrentSnapshot snapshot;

  final bool stale;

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
    final narrowed =
        view.filtered || controller.text.isNotEmpty || choice != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (snapshot.serverReported)
          SpeedStrip(
            server: snapshot.server,
            fetchedAt: snapshot.fetchedAt,
            stale: stale,
          ),
        _Summary(
          snapshot: snapshot,
          selected: view.group,
          onSelected: viewController.showGroup,
        ),
        if (library.configured)
          _LibraryChoices(
            failed: library.failed,
            complete: library.complete,
            choice: choice,
            inQueue: inQueue,
            notInQueue: notInQueue,
            onChoice: onChoice,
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
              Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ExcludeSemantics(
                      child: Icon(Icons.filter_alt_off_outlined),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        stale
                            ? strings.torrentsNoMatchStale
                            : strings.torrentsNoMatch,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                style: const ButtonStyle(
                  minimumSize: WidgetStatePropertyAll(Size(48, 48)),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: onClear,
                icon: const Icon(Icons.clear_all),
                label: Text(strings.torrentsShowEvery),
              ),
            ],
          ),
      ],
    );
  }
}

enum LibraryChoice { inQueue, notInQueue }

class _LibraryChoices extends StatelessWidget {
  const _LibraryChoices({
    required this.failed,
    required this.complete,
    required this.choice,
    required this.inQueue,
    required this.notInQueue,
    required this.onChoice,
  });

  final bool failed;

  final bool complete;

  final LibraryChoice? choice;

  final int inQueue;

  final int notInQueue;

  final ValueChanged<LibraryChoice?> onChoice;

  @override
  Widget build(BuildContext context) {
    final strings = QbittorrentLocalizations.of(context);
    Widget chip({
      required LibraryChoice value,
      required IconData icon,
      required String label,
      required String word,
      required int count,
    }) {
      final isSelected = choice == value;
      return WrappingChip.filter(
        label: label,
        semanticsLabel: strings.torrentsSummaryLabel(word, count),
        selected: isSelected,
        avatar: Icon(icon),
        onSelected: (_) => onChoice(isSelected ? null : value),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (complete)
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  strings.torrentsLibraryTitle,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                chip(
                  value: LibraryChoice.inQueue,
                  icon: Icons.video_library_outlined,
                  label: strings.torrentsGroupInQueue(inQueue),
                  word: strings.torrentsWordInQueue,
                  count: inQueue,
                ),
                chip(
                  value: LibraryChoice.notInQueue,
                  icon: Icons.link_off,
                  label: strings.torrentsGroupNotInQueue(notInQueue),
                  word: strings.torrentsWordNotInQueue,
                  count: notInQueue,
                ),
              ],
            ),
          Text(strings.torrentsLibraryNote),
          if (failed) Text(strings.torrentsLibraryUnread),
        ],
      ),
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
