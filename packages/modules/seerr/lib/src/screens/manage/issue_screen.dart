import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../l10n/generated/seerr_localizations.dart';
import '../../routes.dart';
import '../request_sends.dart';
import '../seerr_source.dart';
import 'issues_screen.dart';
import 'list_controllers.dart';
import 'manage_changes.dart';
import 'manage_parts.dart';
import 'manage_rules.dart';
import 'send_change.dart';

class IssueScreen extends ConsumerStatefulWidget {
  const IssueScreen({required this.source, required this.id, super.key});

  final SeerrSource source;

  final int id;

  @override
  ConsumerState<IssueScreen> createState() => _IssueScreenState();
}

class _IssueScreenState extends ConsumerState<IssueScreen> {
  final _message = TextEditingController();

  IssueKey get _key => (widget.source, widget.id);

  ChangeKey _change(ChangeKind kind) =>
      (instanceId: widget.source.instanceId, kind: kind, target: widget.id);

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  DiscoveryTitle? _readTitle(Issue issue, {required bool watch}) {
    final source = widget.source;
    final list = issueListProvider(source);
    if (ref.read(list.exists)) {
      final listed = watch ? ref.watch(list) : ref.read(list);
      if (listed case ViewData(:final value)) {
        if (value.titles[issue.mediaRef] case final cached?) return cached;
      }
    }
    final key = (source, issue.mediaRef);
    final read = watch
        ? ref.watch(issueTitleProvider(key))
        : ref.read(issueTitleProvider(key));
    return read.value;
  }

  String _name(Issue issue, {required bool watch}) {
    final strings = SeerrLocalizations.of(context);
    return serverText(issue.title) ??
        _readTitle(issue, watch: watch)?.title ??
        issueTitle(strings, issue);
  }

  Future<void> _refresh() => ref.read(issueProvider(_key).notifier).reload();

  Future<void> _comment(Issue issue) async {
    final strings = SeerrLocalizations.of(context);
    final text = _message.text.trim();
    if (text.isEmpty) return;
    final mark = ref.read(manageSendsProvider)[_change(ChangeKind.comment)];
    if (mark == SendMark.unknown) {
      final confirmed = await showConfirmDialog(
        context,
        title: strings.commentAgainTitle,
        target: _name(issue, watch: false),
        consequence: strings.commentUnknown,
        confirmLabel: strings.sendAgain,
        destructive: false,
      );
      if (!confirmed || !mounted) return;
    }
    final source = widget.source;
    final id = widget.id;
    final sending = ref
        .read(manageSendsProvider.notifier)
        .send<void>(
          source,
          ChangeKind.comment,
          id,
          () => source.requests.comment(id, text),
        );
    if (sending == null) return;
    final result = await reportChange<void>(
      context,
      sending: sending,
      accepted: strings.commentAdded,
      unknown: strings.commentOutcomeUnknown,
      refused: strings.commentRefused,
    );
    if (result is Ok && mounted && _message.text.trim() == text) {
      _message.clear();
    }
  }

  Future<void> _setStatus(Issue issue, IssueStatus status) async {
    final strings = SeerrLocalizations.of(context);
    final name = _name(issue, watch: false);
    final source = widget.source;
    final id = widget.id;
    final sending = ref
        .read(manageSendsProvider.notifier)
        .send<void>(
          source,
          ChangeKind.issueStatus,
          id,
          () => source.requests.setIssueStatus(id, status),
        );
    if (sending == null) return;
    await reportChange<void>(
      context,
      sending: sending,
      accepted: status == IssueStatus.resolved
          ? strings.resolved(name)
          : strings.reopened(name),
      unknown: strings.changeUnknown(name),
      refused: (reason) => strings.changeRefused(name, reason),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final state = ref.watch(issueProvider(_key));
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.issueScreenTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.refresh,
            onPressed: () => unawaited(_refresh()),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: StateScaffold<IssuePage>(
            state: state,
            itemId: widget.id,
            onRetry: () => unawaited(_refresh()),
            builder: (context, page, {required isStale}) => LayoutBuilder(
              builder: (context, constraints) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(screenMargin(constraints.maxWidth)),
                children: switch (page.issue) {
                  null => [Text(strings.issuesRefused)],
                  final issue => _issue(
                    context,
                    issue,
                    page.user,
                    isStale: isStale,
                  ),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _issue(
    BuildContext context,
    Issue issue,
    SessionUser user, {
    required bool isStale,
  }) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final marks = ref.watch(manageSendsProvider);
    final commentMark = marks[_change(ChangeKind.comment)];
    final statusSending =
        marks[_change(ChangeKind.issueStatus)] == SendMark.sending;
    final mayChange = mayChangeIssue(issue, user);
    final reporter = serverText(issue.createdBy.name);
    final turned = switch (issue.status) {
      IssueStatus.open => (IssueStatus.resolved, strings.resolveIssue),
      IssueStatus.resolved => (IssueStatus.open, strings.reopenIssue),
      IssueStatus.unknown => null,
    };
    final read = _readTitle(issue, watch: true);
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IssuePoster(
            source: widget.source,
            mediaRef: issue.mediaRef,
            title: read,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _name(issue, watch: true),
                  style: theme.textTheme.titleLarge,
                ),
                IssueTypeChip(issue.type),
                if (issueScope(strings, issue) case final scope?) Text(scope),
                if (reporter != null) Text(strings.reportedBy(reporter)),
                Text(formatMoment(context, issue.createdAt)),
                IssueStatusLine(issue.status),
              ],
            ),
          ),
        ],
      ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton(
          onPressed: () => unawaited(
            context.push<void>(
              ModuleRoute(
                instanceId: widget.source.instanceId,
                path: titleRefPath(titlePattern, issue.mediaRef),
              ).location,
            ),
          ),
          child: Text(strings.openTitle),
        ),
      ),
      if (mayChange && turned != null)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton(
            onPressed: isStale || statusSending
                ? null
                : () => unawaited(_setStatus(issue, turned.$1)),
            child: Text(turned.$2),
          ),
        ),
      const SizedBox(height: 16),
      Semantics(
        header: true,
        child: Text(strings.comments, style: theme.textTheme.titleMedium),
      ),
      if (issue.comments.isEmpty) Text(strings.commentsNone),
      for (final comment in issue.comments)
        Padding(
          key: ValueKey(comment.id),
          padding: const EdgeInsets.only(top: 12),
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    ?serverText(comment.author.name),
                    formatMoment(context, comment.createdAt),
                  ].join(' · '),
                  style: theme.textTheme.titleSmall,
                ),
                Text(commentText(comment.message)),
              ],
            ),
          ),
        ),
      if (mayChange) ...[
        const SizedBox(height: 16),
        TextField(
          controller: _message,
          minLines: 2,
          maxLines: 6,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: strings.commentLabel,
            border: const OutlineInputBorder(),
          ),
        ),
        if (commentMark == SendMark.unknown) ...[
          const SizedBox(height: 8),
          Semantics(liveRegion: true, child: Text(strings.commentUnknown)),
        ],
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: ValueListenableBuilder(
            valueListenable: _message,
            builder: (context, value, _) => FilledButton(
              onPressed:
                  isStale ||
                      commentMark == SendMark.sending ||
                      value.text.trim().isEmpty
                  ? null
                  : () => unawaited(_comment(issue)),
              child: Text(
                commentMark == SendMark.sending
                    ? strings.commentSending
                    : strings.addComment,
              ),
            ),
          ),
        ),
      ],
    ];
  }
}
