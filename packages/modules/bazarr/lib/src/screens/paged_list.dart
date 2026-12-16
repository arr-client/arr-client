import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import 'list_controllers.dart';

class PagedList<T> extends StatelessWidget {
  const PagedList({
    required this.state,
    required this.controller,
    required this.emptyMessage,
    required this.row,
    required this.storageKey,
    this.note,
    this.header,
    this.onRefresh,
    super.key,
  });

  final Widget? header;

  final VoidCallback? onRefresh;

  final ViewState<Pages<T>> state;

  final PagedController<T> controller;

  final String emptyMessage;

  final Widget Function(T item) row;

  final Object storageKey;

  final String? note;

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    Future<void> reload() {
      onRefresh?.call();
      return controller.reload();
    }

    void refresh() => unawaited(reload());
    return RefreshIndicator(
      onRefresh: reload,
      child: StateScaffold<Pages<T>>(
        state: state,
        onRetry: refresh,
        isEmpty: (pages) => pages.items.isEmpty && !pages.hasMore,
        emptyMessage: emptyMessage,
        builder: (context, pages, {required isStale}) => LayoutBuilder(
          builder: (context, constraints) => ListView.separated(
            key: PageStorageKey(storageKey),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.symmetric(
              horizontal: screenMargin(constraints.maxWidth),
              vertical: 8,
            ),
            itemCount: pages.items.length + 2,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ?header,
                    TextButton.icon(
                      onPressed: refresh,
                      icon: const Icon(Icons.refresh),
                      label: Text(strings.refresh),
                    ),
                    if (note != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(note!),
                      ),
                  ],
                );
              }
              if (index <= pages.items.length) {
                return row(pages.items[index - 1]);
              }
              return PagedMore(
                pages: pages,
                onMore: isStale ? null : () => unawaited(controller.loadMore()),
              );
            },
          ),
        ),
      ),
    );
  }
}

class PagedMore extends StatelessWidget {
  const PagedMore({required this.pages, required this.onMore, super.key});

  final Pages<Object?> pages;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    if (!pages.hasMore) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          if (pages.moreFailure case final failure?)
            Semantics(
              liveRegion: true,
              child: Text(failureMessage(context, failure)),
            ),
          if (pages.loadingMore)
            LinearProgressIndicator(
              semanticsLabel: UiLocalizations.of(context).loading,
            )
          else
            OutlinedButton(
              onPressed: onMore,
              child: Text(BazarrLocalizations.of(context).showMore),
            ),
        ],
      ),
    );
  }
}
