import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import 'prowlarr_source.dart';
import 'search_controller.dart';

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
                        Text(strings.indexersNote),
                        TextButton.icon(
                          onPressed: () => unawaited(refresh()),
                          icon: const Icon(Icons.refresh),
                          label: Text(strings.indexersRefresh),
                        ),
                      ],
                    )
                  : _IndexerRow(indexers[index - 1], onHistory: onHistory),
            ),
          );
        },
      ),
    );
  }
}

class _IndexerRow extends StatelessWidget {
  const _IndexerRow(this.indexer, {required this.onHistory});

  final Indexer indexer;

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

    Widget warning(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: MediaQuery.textScalerOf(context).scale(16),
            color: theme.colorScheme.error,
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
            if (indexer.enabled)
              Text(strings.indexerOn, style: note)
            else
              warning(Icons.block, strings.indexerOff),
            if (paused)
              warning(
                Icons.warning_amber,
                strings.indexerPaused(
                  formatDay(context, until),
                  formatTime(context, until),
                ),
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
