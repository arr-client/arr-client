import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import 'prowlarr_source.dart';
import 'search_controller.dart';
import 'setup_controller.dart';

class IndexersTab extends ConsumerStatefulWidget {
  const IndexersTab({
    required this.source,
    required this.onHistory,
    this.only,
    super.key,
  });

  final ProwlarrSource source;

  final ValueChanged<Indexer> onHistory;

  final int? only;

  @override
  ConsumerState<IndexersTab> createState() => _IndexersTabState();
}

class _IndexersTabState extends ConsumerState<IndexersTab> {
  late int? _only = widget.only;

  @override
  void didUpdateWidget(IndexersTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.only != oldWidget.only) _only = widget.only;
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    final onHistory = widget.onHistory;
    final strings = ProwlarrLocalizations.of(context);
    final provider = indexersProvider(source);
    Future<void> refresh() => ref.read(provider.notifier).refresh();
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
          final indexers = _only == null
              ? all
              : [
                  for (final indexer in all)
                    if (indexer.id == _only) indexer,
                ];
          return LayoutBuilder(
            builder: (context, constraints) => ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: screenMargin(constraints.maxWidth),
                vertical: 8,
              ),
              itemCount: indexers.length + 1,
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemBuilder: (context, index) => index == 0
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_only != null)
                          TextButton.icon(
                            onPressed: () => setState(() => _only = null),
                            icon: const Icon(Icons.clear_all),
                            label: Text(strings.indexersShowAll),
                          ),
                        if (all.any((indexer) => !indexer.failuresRead))
                          _StatusUnread(onRetry: () => unawaited(refresh())),
                        Text(strings.indexersNote),
                        TextButton.icon(
                          onPressed: () => unawaited(refresh()),
                          icon: const Icon(Icons.refresh),
                          label: Text(strings.indexersRefresh),
                        ),
                      ],
                    )
                  : _IndexerRow(
                      indexers[index - 1],
                      tags: tagLabels[indexers[index - 1].id] ?? const [],
                      onHistory: onHistory,
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _IndexerRow extends StatelessWidget {
  const _IndexerRow(
    this.indexer, {
    required this.tags,
    required this.onHistory,
  });

  final Indexer indexer;

  final List<String> tags;

  final ValueChanged<Indexer> onHistory;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final shared = UiLocalizations.of(context);
    final theme = Theme.of(context);
    final note = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final until = indexer.failureUntil;
    final paused = until != null && until.isAfter(DateTime.now());

    final colors = ItemStateColors.ofContext(context);

    Widget status(IconData icon, StateTone tone, String text) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: MediaQuery.textScalerOf(context).scale(16),
            color: tone.accent,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (serverText(indexer.name) case final name?)
              Text(name, style: theme.textTheme.titleSmall),
            if (switch (indexer.protocol) {
                  DownloadProtocol.torrent => shared.releaseTorrent,
                  DownloadProtocol.usenet => shared.releaseUsenet,
                  DownloadProtocol.unknown => null,
                }
                case final protocol?)
              Text(protocol, style: note),
            if (!indexer.enabled)
              status(Icons.block, colors.unmonitored, strings.indexerOff)
            else if (paused)
              status(
                Icons.pause_circle_outline,
                colors.needsAttention,
                strings.indexerPaused(
                  formatDay(context, until),
                  formatTime(context, until),
                ),
              )
            else
              status(
                Icons.check_circle_outline,
                colors.downloaded,
                strings.indexerOn,
              ),
            if (tags.isNotEmpty)
              status(
                Icons.sell_outlined,
                colors.unreleased,
                strings.applicationTags(tags.join(', ')),
              ),
            if (indexer.lastFailure case final failed?)
              Text(
                strings.indexerLastFailure(
                  formatDay(context, failed),
                  formatTime(context, failed),
                ),
                style: note,
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => onHistory(indexer),
                icon: const Icon(Icons.history),
                label: Text(strings.indexerHistory),
              ),
            ),
          ],
        ),
      ),
    );
  }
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
