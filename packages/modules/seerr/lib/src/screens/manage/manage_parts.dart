library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../l10n/generated/seerr_localizations.dart';
import '../title_parts.dart';
import 'listing_controller.dart';

String issueTypeLabel(SeerrLocalizations strings, IssueType type) =>
    switch (type) {
      IssueType.video => strings.issueTypeVideo,
      IssueType.audio => strings.issueTypeAudio,
      IssueType.subtitles => strings.issueTypeSubtitles,
      IssueType.other => strings.issueTypeOther,
    };

IconData issueTypeIcon(IssueType type) => switch (type) {
  IssueType.video => Icons.videocam_outlined,
  IssueType.audio => Icons.volume_up_outlined,
  IssueType.subtitles => Icons.subtitles_outlined,
  IssueType.other => Icons.report_problem_outlined,
};

class IssueTypeChip extends StatelessWidget {
  const IssueTypeChip(this.type, {super.key});

  final IssueType type;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: colors.outline),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                issueTypeIcon(type),
                size: MediaQuery.textScalerOf(context).scale(16),
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  issueTypeLabel(SeerrLocalizations.of(context), type),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String? issueStatusLabel(SeerrLocalizations strings, IssueStatus status) =>
    switch (status) {
      IssueStatus.open => strings.issueOpen,
      IssueStatus.resolved => strings.issueResolved,
      IssueStatus.unknown => null,
    };

IconData issueStatusIcon(IssueStatus status) => switch (status) {
  IssueStatus.open => Icons.error_outline,
  IssueStatus.resolved => Icons.check_circle,
  IssueStatus.unknown => Icons.help_outline,
};

ItemState? issueStatusState(IssueStatus status) => switch (status) {
  IssueStatus.open => ItemState.needsAttention,
  IssueStatus.resolved => ItemState.downloaded,
  IssueStatus.unknown => null,
};

String? issueScope(SeerrLocalizations strings, Issue issue) {
  final season = issue.problemSeason;
  final episode = issue.problemEpisode;
  return switch ((season, episode)) {
    (final int season, final int episode) => strings.issueSeasonEpisode(
      season,
      episode,
    ),
    (final int season, null) => strings.issueSeasonOnly(season),
    (null, final int episode) => strings.issueEpisodeOnly(episode),
    (null, null) => null,
  };
}

class IssueStatusLine extends StatelessWidget {
  const IssueStatusLine(this.status, {super.key});

  final IssueStatus status;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final word = issueStatusLabel(strings, status);
    if (word == null) return const SizedBox.shrink();
    final state = issueStatusState(status);
    if (state == null) return IconLine(issueStatusIcon(status), word);
    final tone = state.tone(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tone.container,
          border: Border.all(color: tone.accent),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                issueStatusIcon(status),
                size: MediaQuery.textScalerOf(context).scale(16),
                color: tone.accent,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(word, style: TextStyle(color: tone.onContainer)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final _unprintable = RegExp(r'[^\P{C}\n]', unicode: true);

String commentText(String message) => message
    .replaceAll('\r\n', '\n')
    .replaceAll('\t', ' ')
    .replaceAll(_unprintable, '\u{fffd}')
    .trim();

String formatMoment(BuildContext context, DateTime instant) =>
    '${formatDay(context, instant)}, ${formatTime(context, instant)}';

class PermissionsUnread extends StatelessWidget {
  const PermissionsUnread({
    required this.failure,
    required this.onRetry,
    super.key,
  });

  final ServiceFailure failure;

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

class ListAgeFrame extends ConsumerStatefulWidget {
  const ListAgeFrame({required this.readAt, required this.child, super.key});

  final DateTime? readAt;

  final Widget child;

  @override
  ConsumerState<ListAgeFrame> createState() => _ListAgeFrameState();
}

class _ListAgeFrameState extends ConsumerState<ListAgeFrame> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
      const Duration(seconds: 15),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  String? _age(SeerrLocalizations strings) {
    final readAt = widget.readAt;
    if (readAt == null) return null;
    final age = ref.read(listClockProvider)().difference(readAt);
    if (age.inDays > 0) return strings.listReadDays(age.inDays);
    if (age.inHours > 0) return strings.listReadHours(age.inHours);
    if (age.inMinutes > 0) return strings.listReadMinutes(age.inMinutes);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final age = _age(SeerrLocalizations.of(context));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        age == null
            ? const SizedBox.shrink()
            : LayoutBuilder(
                builder: (context, constraints) => Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenMargin(constraints.maxWidth),
                    vertical: 4,
                  ),
                  child: IconLine(Icons.schedule, age),
                ),
              ),
        Expanded(child: widget.child),
      ],
    );
  }
}

class ListingScaffold<T> extends StatelessWidget {
  const ListingScaffold({
    required this.title,
    required this.state,
    required this.controller,
    required this.emptyMessage,
    required this.row,
    this.emptyBuilder,
    this.refusedMessage,
    this.forbiddenMessage,
    this.rejectedMessage,
    this.rejectedLabel,
    this.onRejected,
    this.header,
    this.holdPoll,
    super.key,
  });

  final bool Function()? holdPoll;

  final String title;

  final ViewState<Listing<T>> state;

  final ListingController<T> controller;

  final String emptyMessage;

  final Widget Function(BuildContext context, {required bool isStale})?
  emptyBuilder;

  final String? refusedMessage;

  final String? forbiddenMessage;

  final String? rejectedMessage;

  final String? rejectedLabel;

  final VoidCallback? onRejected;

  final Widget? header;

  final Widget Function(Listing<T> listing, T item, {required bool isStale})
  row;

  @override
  Widget build(BuildContext context) {
    void refresh() => unawaited(controller.refresh());
    return VisiblePoller(
      interval: listPollInterval,
      maxInterval: listPollMaxInterval,
      poll: () async {
        if (holdPoll?.call() ?? false) return true;
        return controller.poll();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: SeerrLocalizations.of(context).refresh,
              onPressed: refresh,
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, constraints) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (header case final header?)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: constraints.maxHeight / 2,
                    ),
                    child: SingleChildScrollView(primary: false, child: header),
                  ),
                Expanded(child: _list(context, refresh)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _list(BuildContext context, VoidCallback refresh) {
    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: switch (state) {
        ViewError(failure: Forbidden()) when forbiddenMessage != null =>
          StateMessage(
            icon: Icons.lock_outline,
            message: forbiddenMessage!,
            announce: true,
            action: FilledButton(
              onPressed: refresh,
              child: Text(UiLocalizations.of(context).retry),
            ),
          ),
        ViewError(failure: Validation()) when rejectedMessage != null =>
          StateMessage(
            icon: Icons.filter_alt_off_outlined,
            message: rejectedMessage!,
            announce: true,
            action: FilledButton(
              onPressed: onRejected,
              child: Text(rejectedLabel ?? ''),
            ),
          ),
        _ => StateScaffold<Listing<T>>(
          state: state,
          onRetry: refresh,
          isEmpty: (listing) =>
              listing.permitted && listing.items.isEmpty && !listing.hasMore,
          emptyMessage: emptyMessage,
          emptyBuilder: emptyBuilder == null
              ? null
              : (context, listing, {required isStale}) =>
                    emptyBuilder!(context, isStale: isStale),
          builder: (context, listing, {required isStale}) => ListAgeFrame(
            readAt: isStale ? null : listing.readAt,
            child: LayoutBuilder(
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
      },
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

class ChoosingPage extends StatelessWidget {
  const ChoosingPage({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: Center(
      child: CircularProgressIndicator(
        semanticsLabel: UiLocalizations.of(context).loading,
      ),
    ),
  );
}
