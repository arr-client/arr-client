import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../calendar/today.dart';
import 'activity_feed.dart';

typedef OlderLabels = ({String show, String failed, String retry});

typedef FeedEmpty = ({
  IconData icon,
  String message,
  String? note,
  String stale,
  List<EmptyAction> actions,
});

class FeedList<T> extends ConsumerWidget {
  const FeedList({
    required this.feed,
    required this.rowBuilder,
    required this.dateOf,
    required this.controller,
    required this.emptyMessage,
    required this.older,
    this.empty,
    this.head = const [],
    super.key,
  });

  final FeedEmpty? empty;

  final FeedState<T> feed;
  final Widget Function(FeedRow<T> row) rowBuilder;
  final DateTime Function(T item) dateOf;
  final ActivityFeed<T> controller;
  final String emptyMessage;
  final OlderLabels older;
  final List<Widget> head;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sources = feed.sources;
    final empty = this.empty;
    if (sources.every((s) => s.items == null && s.failure == null)) {
      final spinner = Center(
        child: CircularProgressIndicator(
          semanticsLabel: UiLocalizations.of(context).loading,
        ),
      );
      return head.isEmpty
          ? spinner
          : ListView(
              children: [
                ...head,
                Padding(padding: const EdgeInsets.all(32), child: spinner),
              ],
            );
    }
    final notices = [
      for (final source in sources)
        if (source.items == null || source.failure != null)
          _SourceNotice(
            key: ValueKey(('notice', source.id)),
            source: source,
            onRetry: () => unawaited(controller.retry(source.id)),
          ),
    ];
    final rows = feed.rows;
    final today = ref.watch(todayProvider);
    final yesterday = addDays(today, -1);
    final relative = showRelativeDates(context);
    final strings = AppLocalizations.of(context);
    String heading(DateTime day) {
      final date = formatDay(context, day);
      if (!relative) return date;
      if (day == today) return strings.calendarTodayDate(date);
      if (day == yesterday) return strings.homeYesterdayDate(date);
      return date;
    }

    final entries = <({DateTime? day, int row})>[];
    DateTime? previous;
    for (final (index, row) in rows.indexed) {
      final day = dayOf(dateOf(row.item));
      if (day != previous) entries.add((day: day, row: index));
      entries.add((day: null, row: index));
      previous = day;
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = EdgeInsets.symmetric(
          horizontal: screenMargin(constraints.maxWidth),
        );
        Widget inset(Widget child) => Padding(padding: margin, child: child);
        final above = [...head, ...notices];
        final below = [
          if (rows.isEmpty && feed.next.isEmpty)
            if (notices.isEmpty)
              inset(
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: empty == null
                      ? Text(emptyMessage, textAlign: TextAlign.center)
                      : EmptyStateBody(
                          icon: empty.icon,
                          message: empty.message,
                          note: empty.note,
                          actions: empty.actions,
                        ),
                ),
              )
            else if (empty != null && sources.every((s) => s.items != null))
              inset(
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: EmptyStateBody(icon: empty.icon, message: empty.stale),
                ),
              ),
          for (final source in sources)
            if (source.moreFailure case final failure?)
              inset(
                Column(
                  key: ValueKey(('older', source.id)),
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        [
                          if (sources.length > 1) source.instance.instance.name,
                          older.failed,
                          failureMessage(context, failure),
                        ].join('\n'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    TextButton(
                      onPressed: source.isStale
                          ? null
                          : () => unawaited(
                              controller.retry(source.id, older: true),
                            ),
                      child: Text(older.retry),
                    ),
                  ],
                ),
              ),
          if (sources.any((source) => source.loadingMore))
            Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: CircularProgressIndicator(
                  semanticsLabel: UiLocalizations.of(context).loading,
                ),
              ),
            )
          else if (feed.next.isNotEmpty)
            Center(
              child: TextButton(
                onPressed: feed.next.any((source) => source.refreshing)
                    ? null
                    : () => unawaited(controller.loadMore()),
                child: Text(older.show),
              ),
            ),
        ];
        return RefreshIndicator(
          onRefresh: controller.refresh,
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 8),
            itemCount: above.length + entries.length + below.length,
            itemBuilder: (context, index) {
              if (index < above.length) return above[index];
              final at = index - above.length;
              if (at >= entries.length) return below[at - entries.length];
              final entry = entries[at];
              if (entry.day case final day?) {
                return DayHeading(heading(day), key: ValueKey(('day', day)));
              }
              return inset(rowBuilder(rows[entry.row]));
            },
          ),
        );
      },
    );
  }
}

class _SourceNotice<T> extends StatelessWidget {
  const _SourceNotice({required this.source, required this.onRetry, super.key});

  final FeedSource<T> source;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final name = source.instance.instance.name;
    final failure = source.failure;
    final fetchedAt = source.fetchedAt;

    if (source.items != null && fetchedAt != null) {
      return StaleNotice(
        source: name,
        staleness: Staleness(
          fetchedAt: fetchedAt,
          failure: source.refreshing ? null : failure,
        ),
        onRetry: onRetry,
      );
    }
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(name, style: theme.textTheme.titleSmall),
            if (failure == null || source.refreshing)
              LinearProgressIndicator(
                semanticsLabel: strings.activityLoadingFrom(name),
              )
            else ...[
              Semantics(
                liveRegion: true,
                child: Text(failureMessage(context, failure)),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: onRetry,
                  child: Text(UiLocalizations.of(context).retry),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
