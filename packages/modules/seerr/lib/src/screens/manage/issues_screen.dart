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
import '../title_parts.dart';
import 'list_controllers.dart';
import 'manage_parts.dart';

/// What names the title of [issue], also where it could not be read.
String issueTitle(SeerrLocalizations strings, Issue issue) =>
    serverText(issue.title) ??
    strings.unnamedTitle(
      mediaTypeLabel(strings, issue.mediaRef.mediaType),
      '${issue.mediaRef.tmdbId}',
    );

/// The issues of one instance, open and resolved: spec story 9, scenario 5.
///
/// It must be below a Riverpod `ProviderScope`.
class IssuesScreen extends ConsumerWidget {
  /// Creates the screen of [source].
  const IssuesScreen({required this.source, super.key});

  /// The instance's.
  final SeerrSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SeerrLocalizations.of(context);
    final state = ref.watch(issueListProvider(source));
    return ListingScaffold<Issue>(
      title: strings.issuesTitle,
      state: state,
      controller: ref.read(issueListProvider(source).notifier),
      emptyMessage: strings.issuesNone,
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
    // What is read and what is tapped are one thing.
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
              if (reporter != null) Text(strings.reportedBy(reporter)),
              Text(formatDay(context, issue.createdAt)),
              if (issueStatusLabel(strings, issue.status) case final status?)
                IconLine(issueStatusIcon(issue.status), status),
            ],
          ),
        ),
      ),
    );
  }
}
