import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../l10n/generated/seerr_localizations.dart';
import '../../routes.dart';
import '../labels.dart';
import '../seerr_source.dart';
import 'issue_filter_bar.dart';
import 'list_controllers.dart';
import 'manage_parts.dart';

String issueTitle(SeerrLocalizations strings, Issue issue) =>
    serverText(issue.title) ??
    strings.unnamedTitle(
      mediaTypeLabel(strings, issue.mediaRef.mediaType),
      '${issue.mediaRef.tmdbId}',
    );

class IssuesScreen extends ConsumerWidget {
  const IssuesScreen({required this.source, super.key});

  final SeerrSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SeerrLocalizations.of(context);
    final state = ref.watch(issueListProvider(source));
    final choices = ref.watch(issueViewProvider(source.instanceId));
    final permitted = switch (state) {
      ViewData(:final value) => value.permitted,
      _ => false,
    };
    return ListingScaffold<Issue>(
      title: strings.issuesTitle,
      state: state,
      controller: ref.read(issueListProvider(source).notifier),
      header: permitted ? IssueFilterBar(source: source) : null,
      emptyMessage: issuesEmptyMessage(strings, choices.filter),
      refusedMessage: strings.issuesRefused,
      row: (listing, issue, {required isStale}) =>
          _IssueRow(source: source, issue: issue),
    );
  }
}

class _IssueRow extends StatelessWidget {
  const _IssueRow({required this.source, required this.issue});

  final SeerrSource source;
  final Issue issue;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final reporter = serverText(issue.createdBy.name);
    return MergeSemantics(
      child: InkWell(
        onTap: () => unawaited(
          context.push<void>(
            ModuleRoute(
              instanceId: source.instanceId,
              path: issuePattern.replaceFirst(':issueId', '${issue.id}'),
            ).location,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                issueTitle(strings, issue),
                style: theme.textTheme.titleMedium,
              ),
              Text(issueTypeLabel(strings, issue.type)),
              if (issueScope(strings, issue) case final scope?) Text(scope),
              if (reporter != null) Text(strings.reportedBy(reporter)),
              Text(formatDay(context, issue.createdAt)),
              IssueStatusLine(issue.status),
            ],
          ),
        ),
      ),
    );
  }
}
