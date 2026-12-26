library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../adapters/issue_query.dart';
import '../../l10n/generated/seerr_localizations.dart';
import '../empty_state.dart';
import '../seerr_source.dart';
import 'list_controllers.dart';
import 'request_filter_bar.dart';

String issueFilterLabel(SeerrLocalizations strings, IssueFilter filter) =>
    switch (filter) {
      IssueFilter.open => strings.issueOpen,
      IssueFilter.resolved => strings.issueResolved,
      IssueFilter.all => strings.filterAll,
    };

IconData issueFilterIcon(IssueFilter filter) => switch (filter) {
  IssueFilter.open => Icons.error_outline,
  IssueFilter.resolved => Icons.check_circle,
  IssueFilter.all => Icons.list_alt,
};

ItemState? issueFilterTone(IssueFilter filter) => switch (filter) {
  IssueFilter.open => ItemState.needsAttention,
  IssueFilter.resolved => ItemState.downloaded,
  IssueFilter.all => null,
};

String issueSortLabel(SeerrLocalizations strings, IssueSort sort) =>
    switch (sort) {
      IssueSort.added => strings.sortAddedNewest,
      IssueSort.modified => strings.sortChangedNewest,
    };

String issuesEmptyMessage(SeerrLocalizations strings, IssueFilter filter) =>
    switch (filter) {
      IssueFilter.open => strings.issuesNoneOpen,
      IssueFilter.resolved => strings.issuesNoneResolved,
      IssueFilter.all => strings.issuesNone,
    };

Widget issuesEmpty(
  BuildContext context,
  IssueFilter filter, {
  required bool isStale,
  required VoidCallback onDiscover,
  required VoidCallback onShowAll,
}) {
  final strings = SeerrLocalizations.of(context);
  final plain = issuesEmptyMessage(strings, filter);
  if (filter == IssueFilter.all) {
    return EmptyState(
      icon: isStale ? Icons.inbox_outlined : Icons.check_circle_outline,
      message: isStale ? plain : strings.issuesNoneWarm,
      note: isStale ? null : strings.emptyAllClear,
      actions: [
        if (!isStale)
          EmptyAction(
            icon: Icons.explore_outlined,
            label: strings.emptyOpenDiscover,
            onPressed: onDiscover,
          ),
      ],
    );
  }
  final good = filter == IssueFilter.open && !isStale;
  return EmptyState(
    icon: good ? Icons.check_circle_outline : Icons.filter_alt_off_outlined,
    message: plain,
    note: good ? strings.emptyAllClear : null,
    actions: [
      EmptyAction(
        icon: Icons.list_alt,
        label: strings.issuesShowAll,
        onPressed: onShowAll,
      ),
    ],
  );
}

class IssueFilterBar extends ConsumerWidget {
  const IssueFilterBar({required this.source, super.key});

  final SeerrSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SeerrLocalizations.of(context);
    final choices = ref.watch(issueViewProvider(source.instanceId));
    final controller = ref.read(issueViewProvider(source.instanceId).notifier);
    final counts = switch (ref.watch(issueCountsProvider(source))) {
      AsyncData(value: Ok(:final value)) => value,
      _ => null,
    };
    final sortNow = issueSortLabel(strings, choices.sort);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (counts != null && !counts.everyone)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(strings.issuesOwnOnly),
          ),
        FilterGroup(
          label: strings.issueFilterGroup,
          children: [
            for (final filter in IssueFilter.values)
              FilterChoice(
                label: switch (counts) {
                  final IssueCounts counts => strings.issueChipCount(
                    issueFilterLabel(strings, filter),
                    counts.of(filter),
                  ),
                  null => issueFilterLabel(strings, filter),
                },
                icon: issueFilterIcon(filter),
                state: issueFilterTone(filter),
                selected: choices.filter == filter,
                onSelected: () {
                  if (choices.filter != filter) {
                    controller.choose(choices.copyWith(filter: filter));
                  }
                },
              ),
          ],
        ),
        FilterGroup(
          label: null,
          children: [
            PopupMenuButton<IssueSort>(
              tooltip: strings.sortButton(sortNow),
              onSelected: (value) =>
                  controller.choose(choices.copyWith(sort: value)),
              itemBuilder: (context) => [
                for (final sort in IssueSort.values)
                  CheckedPopupMenuItem(
                    value: sort,
                    checked: sort == choices.sort,
                    child: Text(issueSortLabel(strings, sort)),
                  ),
              ],
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.sort),
                      const SizedBox(width: 8),
                      Flexible(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width - 96,
                          ),
                          child: Text(strings.sortButton(sortNow)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
