/// What the screens of requests and issues share.
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../l10n/generated/seerr_localizations.dart';
import 'listing_controller.dart';

/// What is wrong, as the user reported it.
String issueTypeLabel(SeerrLocalizations strings, IssueType type) =>
    switch (type) {
      IssueType.video => strings.issueTypeVideo,
      IssueType.audio => strings.issueTypeAudio,
      IssueType.subtitles => strings.issueTypeSubtitles,
      IssueType.other => strings.issueTypeOther,
    };

/// Open or resolved; null for a status the app does not know.
String? issueStatusLabel(SeerrLocalizations strings, IssueStatus status) =>
    switch (status) {
      IssueStatus.open => strings.issueOpen,
      IssueStatus.resolved => strings.issueResolved,
      IssueStatus.unknown => null,
    };

/// The icon that goes with [issueStatusLabel].
IconData issueStatusIcon(IssueStatus status) => switch (status) {
  IssueStatus.open => Icons.error_outline,
  IssueStatus.resolved => Icons.check_circle_outline,
  IssueStatus.unknown => Icons.help_outline,
};

// Everything that could disguise what is said, but line breaks.
final _unprintable = RegExp(r'[^\P{C}\n]', unicode: true);

/// A comment that someone wrote, whole and with its lines, but harmless.
String commentText(String message) => message
    .replaceAll('\r\n', '\n')
    .replaceAll('\t', ' ')
    .replaceAll(_unprintable, '\u{fffd}')
    .trim();

/// When something was written, as a day and a time.
String formatMoment(BuildContext context, DateTime instant) =>
    '${formatDay(context, instant)}, ${formatTime(context, instant)}';

/// Says why the user's permissions are unknown, and offers to ask again.
class PermissionsUnread extends StatelessWidget {
  /// Creates a [PermissionsUnread].
  const PermissionsUnread({
    required this.failure,
    required this.onRetry,
    super.key,
  });

  /// Why.
  final ServiceFailure failure;

  /// Reads again.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(SeerrLocalizations.of(context).changesUnread),
      Text(failureMessage(context, failure)),
      TextButton(
        onPressed: onRetry,
        child: Text(UiLocalizations.of(context).retry),
      ),
    ],
  );
}

/// The screen of a list read a page at a time, in each of its states.
class ListingScaffold<T> extends StatelessWidget {
  /// Creates a [ListingScaffold].
  const ListingScaffold({
    required this.title,
    required this.state,
    required this.controller,
    required this.emptyMessage,
    required this.row,
    this.refusedMessage,
    super.key,
  });

  /// The screen's title.
  final String title;

  /// What was read.
  final ViewState<Listing<T>> state;

  /// Reads it.
  final ListingController<T> controller;

  /// Shown when the server lists nothing.
  final String emptyMessage;

  /// Shown when the user may not see the list; for a list that can be refused.
  final String? refusedMessage;

  /// Builds one item. When `isStale` is true, it offers no change.
  final Widget Function(Listing<T> listing, T item, {required bool isStale})
  row;

  @override
  Widget build(BuildContext context) {
    void refresh() => unawaited(controller.reload());
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          // Pulling down does this too, which a screen reader cannot.
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: SeerrLocalizations.of(context).refresh,
            onPressed: refresh,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: controller.reload,
          child: StateScaffold<Listing<T>>(
            state: state,
            onRetry: refresh,
            isEmpty: (listing) =>
                listing.permitted && listing.items.isEmpty && !listing.hasMore,
            emptyMessage: emptyMessage,
            builder: (context, listing, {required isStale}) => LayoutBuilder(
              builder: (context, constraints) {
                final padding = EdgeInsets.symmetric(
                  horizontal: screenMargin(constraints.maxWidth),
                  vertical: 8,
                );
                if (!listing.permitted) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: padding,
                    children: [Text(refusedMessage ?? emptyMessage)],
                  );
                }
                return ListView.separated(
                  key: PageStorageKey(controller.list),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: padding,
                  // What is unknown of the user comes first, the next page
                  // last.
                  itemCount: listing.items.length + 2,
                  separatorBuilder: (context, index) => index == 0
                      ? const SizedBox.shrink()
                      : const Divider(height: 1),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return switch (listing.userFailure) {
                        final failure? => PermissionsUnread(
                          failure: failure,
                          onRetry: refresh,
                        ),
                        null => const SizedBox.shrink(),
                      };
                    }
                    if (index <= listing.items.length) {
                      return row(
                        listing,
                        listing.items[index - 1],
                        isStale: isStale,
                      );
                    }
                    return _more(context, listing, isStale: isStale);
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _more(
    BuildContext context,
    Listing<T> listing, {
    required bool isStale,
  }) {
    if (!listing.hasMore) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          if (listing.moreFailure case final failure?)
            Semantics(
              liveRegion: true,
              child: Text(failureMessage(context, failure)),
            ),
          if (listing.loadingMore)
            CircularProgressIndicator(
              semanticsLabel: UiLocalizations.of(context).loading,
            )
          else
            TextButton(
              onPressed: isStale
                  ? null
                  : () => unawaited(controller.loadMore()),
              child: Text(SeerrLocalizations.of(context).loadMore),
            ),
        ],
      ),
    );
  }
}
