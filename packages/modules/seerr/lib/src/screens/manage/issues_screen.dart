import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../adapters/issue_query.dart';
import '../../l10n/generated/seerr_localizations.dart';
import '../../routes.dart';
import '../labels.dart';
import '../seerr_source.dart';
import '../title_parts.dart';
import 'issue_filter_bar.dart';
import 'list_controllers.dart';
import 'listing_controller.dart';
import 'manage_parts.dart';

String issueTitle(SeerrLocalizations strings, Issue issue) =>
    serverText(issue.title) ??
    strings.unnamedTitle(
      mediaTypeLabel(strings, issue.mediaRef.mediaType),
      '${issue.mediaRef.tmdbId}',
    );

class IssuesScreen extends ConsumerStatefulWidget {
  const IssuesScreen({required this.source, this.openOnly = false, super.key});

  final SeerrSource source;

  final bool openOnly;

  @override
  ConsumerState<IssuesScreen> createState() => _IssuesScreenState();
}

class _IssuesScreenState extends ConsumerState<IssuesScreen> {
  var _choosing = false;

  @override
  void initState() {
    super.initState();
    if (widget.openOnly) {
      _choosing = true;
      unawaited(
        Future.microtask(() {
          if (!mounted) return;
          ref
              .read(issueViewProvider(widget.source.instanceId).notifier)
              .choose(const IssueChoices());
          setState(() => _choosing = false);
        }),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    final strings = SeerrLocalizations.of(context);
    if (_choosing) return ChoosingPage(title: strings.issuesTitle);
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
      emptyBuilder: (context, {required isStale}) => issuesEmpty(
        context,
        choices.filter,
        isStale: isStale,
        onDiscover: () => unawaited(
          context.push<void>(
            ModuleRoute(
              instanceId: source.instanceId,
              path: discoverPattern,
            ).location,
          ),
        ),
        onShowAll: () => ref
            .read(issueViewProvider(source.instanceId).notifier)
            .choose(choices.copyWith(filter: IssueFilter.all)),
      ),
      refusedMessage: strings.issuesRefused,
      row: (listing, issue, {required isStale}) =>
          _IssueRow(source: source, listing: listing, issue: issue),
    );
  }
}

class IssuePoster extends StatelessWidget {
  const IssuePoster({
    required this.source,
    required this.mediaRef,
    required this.title,
    super.key,
  });

  final SeerrSource source;

  final DiscoveryRef mediaRef;

  final DiscoveryTitle? title;

  @override
  Widget build(BuildContext context) {
    final read = title;
    if (read != null) {
      return TitlePoster(title: read, artwork: source.artwork, width: 56);
    }
    return SizedBox(
      width: 56,
      height: 84,
      child: ArtworkPoster(
        kind: mediaKindOf(mediaRef.mediaType),
        images: const [],
        artwork: source.artwork,
        width: 56,
      ),
    );
  }
}

class _IssueRow extends ConsumerStatefulWidget {
  const _IssueRow({
    required this.source,
    required this.listing,
    required this.issue,
  });

  final SeerrSource source;
  final Listing<Issue> listing;
  final Issue issue;

  @override
  ConsumerState<_IssueRow> createState() => _IssueRowState();
}

class _IssueRowState extends ConsumerState<_IssueRow> {
  IssueListController? _controller;
  DiscoveryRef? _held;

  void _release() {
    final held = _held;
    if (held != null) _controller?.unwantTitle(held, this);
    _held = null;
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final issue = widget.issue;
    final mediaRef = issue.mediaRef;
    final needed =
        serverText(issue.title) == null &&
        !widget.listing.titles.containsKey(mediaRef);
    if (_held != mediaRef) _release();
    if (needed) {
      final controller = ref.read(issueListProvider(widget.source).notifier);
      _controller = controller;
      _held = mediaRef;
      controller.wantTitle(mediaRef, this);
    }
    return _IssueRowView(
      source: widget.source,
      listing: widget.listing,
      issue: issue,
    );
  }
}

class _IssueRowView extends StatelessWidget {
  const _IssueRowView({
    required this.source,
    required this.listing,
    required this.issue,
  });

  final SeerrSource source;
  final Listing<Issue> listing;
  final Issue issue;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final mediaRef = issue.mediaRef;
    final title = listing.titles[mediaRef];
    final given = serverText(issue.title);
    final kind = mediaTypeLabel(strings, mediaRef.mediaType);
    final name =
        given ??
        title?.title ??
        (listing.unread.contains(mediaRef)
            ? strings.issueTitleUnread(kind, '${mediaRef.tmdbId}')
            : strings.issueTitleReading);
    final facts = title == null ? null : titleFacts(strings, title);
    final reporter = serverText(issue.createdBy.name);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Semantics(
            onTapHint: strings.issueRowHint,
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
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IssuePoster(
                      source: source,
                      mediaRef: mediaRef,
                      title: title,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          IssueStatusLine(issue.status),
                          Text(name, style: theme.textTheme.titleMedium),
                          if (facts != null) Text(facts),
                          IssueTypeChip(issue.type),
                          if (issueScope(strings, issue) case final scope?)
                            Text(scope),
                          if (reporter != null)
                            Text(strings.reportedBy(reporter)),
                          Text(formatDay(context, issue.createdAt)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () => unawaited(
              context.push<void>(
                ModuleRoute(
                  instanceId: source.instanceId,
                  path: titleRefPath(titlePattern, mediaRef),
                ).location,
              ),
            ),
            child: Semantics(
              label: strings.openTitleNamed(name),
              excludeSemantics: true,
              child: Text(strings.openTitle),
            ),
          ),
        ),
      ],
    );
  }
}
