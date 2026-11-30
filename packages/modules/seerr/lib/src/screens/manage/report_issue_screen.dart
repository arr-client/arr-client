import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../l10n/generated/seerr_localizations.dart';
import '../request_sends.dart';
import '../seerr_source.dart';
import '../title_controller.dart';
import '../title_parts.dart';
import 'manage_changes.dart';
import 'manage_parts.dart';
import 'manage_rules.dart';
import 'send_change.dart';

/// Reporting a problem with one title.
class ReportIssueScreen extends ConsumerStatefulWidget {
  /// Creates the screen that reports a problem with [wanted].
  const ReportIssueScreen({
    required this.source,
    required this.wanted,
    super.key,
  });

  /// The instance's.
  final SeerrSource source;

  /// The title.
  final DiscoveryRef wanted;

  @override
  ConsumerState<ReportIssueScreen> createState() => _ReportIssueScreenState();
}

class _ReportIssueScreenState extends ConsumerState<ReportIssueScreen> {
  final _message = TextEditingController();
  var _type = IssueType.video;

  TitleKey get _key => (widget.source, widget.wanted);

  ChangeKey get _change => (
    instanceId: widget.source.instanceId,
    kind: ChangeKind.report,
    target: widget.wanted,
  );

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _refresh() => ref.read(titleProvider(_key).notifier).refresh();

  Future<void> _send(DiscoveryTitle title) async {
    final strings = SeerrLocalizations.of(context);
    final message = _message.text.trim();
    if (message.isEmpty) return;
    if (ref.read(manageSendsProvider)[_change] == SendMark.unknown) {
      final confirmed = await showConfirmDialog(
        context,
        title: strings.reportAgainTitle,
        target: title.title,
        consequence: strings.reportUnknown,
        confirmLabel: strings.sendAgain,
        destructive: false,
      );
      // An edit of the instance takes the screen from under the dialog.
      if (!confirmed || !mounted) return;
    }
    final source = widget.source;
    final type = _type;
    final sending = ref
        .read(manageSendsProvider.notifier)
        .send<Issue>(
          source,
          ChangeKind.report,
          widget.wanted,
          () => source.requests.reportIssue(title, type, message),
        );
    if (sending == null) return;
    final route = ModalRoute.of(context);
    final result = await reportChange<Issue>(
      context,
      sending: sending,
      accepted: strings.reported(title.title),
      unknown: strings.reportOutcomeUnknown(title.title),
      refused: (reason) => strings.reportRefused(title.title, reason),
    );
    // Back to the title.
    if (result is Ok && mounted && (route?.isCurrent ?? false)) {
      await Navigator.maybePop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final state = ref.watch(titleProvider(_key));
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.reportIssue),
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
        child: StateScaffold<TitlePage>(
          state: state,
          itemId: widget.wanted,
          onRetry: () => unawaited(_refresh()),
          builder: (context, page, {required isStale}) =>
              _form(context, page, isStale: isStale),
        ),
      ),
    );
  }

  Widget _form(BuildContext context, TitlePage page, {required bool isStale}) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final title = page.title;
    final user = page.user;
    final mark = ref.watch(manageSendsProvider)[_change];
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        padding: EdgeInsets.all(screenMargin(constraints.maxWidth)),
        children: [
          Text(title.title, style: theme.textTheme.titleLarge),
          Text(titleFacts(strings, title)),
          const SizedBox(height: 16),
          if (page.userFailure case final failure?)
            PermissionsUnread(
              failure: failure,
              onRetry: () => unawaited(_refresh()),
            )
          else if (user == null || !mayReport(user))
            Text(strings.reportRefusedAccount)
          // The server files an issue against its own record of the title.
          else if (title.mediaId == null)
            Text(strings.reportUnknownTitle)
          else ...[
            Text(strings.issueTypeHeading, style: theme.textTheme.titleSmall),
            Wrap(
              spacing: 8,
              children: [
                for (final type in IssueType.values)
                  ChoiceChip(
                    label: Text(issueTypeLabel(strings, type)),
                    selected: _type == type,
                    onSelected: (_) => setState(() => _type = type),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _message,
              minLines: 3,
              maxLines: 8,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: strings.issueMessageLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            if (mark == SendMark.unknown) ...[
              const SizedBox(height: 8),
              Semantics(liveRegion: true, child: Text(strings.reportUnknown)),
            ],
            const SizedBox(height: 16),
            ValueListenableBuilder(
              valueListenable: _message,
              builder: (context, value, _) => FilledButton(
                onPressed:
                    isStale ||
                        mark == SendMark.sending ||
                        value.text.trim().isEmpty
                    ? null
                    : () => unawaited(_send(title)),
                child: Text(
                  mark == SendMark.sending
                      ? strings.reportSending
                      : strings.sendReport,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
