import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/account.dart';
import '../l10n/generated/seerr_localizations.dart';
import 'account_controller.dart';
import 'labels.dart';
import 'seerr_source.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({required this.source, required this.signIn, super.key});

  final SeerrSource source;

  final AuthKind signIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SeerrLocalizations.of(context);
    final account = ref.watch(accountProvider(source));
    Future<void> refresh() => ref.refresh(accountProvider(source).future);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.accountTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.refresh,
            onPressed: () => unawaited(refresh()),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: refresh,
          child: LayoutBuilder(
            builder: (context, constraints) => switch (account.value) {
              null => Center(
                child: CircularProgressIndicator(
                  semanticsLabel: UiLocalizations.of(context).loading,
                ),
              ),
              _ when account.isLoading => Center(
                child: CircularProgressIndicator(
                  semanticsLabel: UiLocalizations.of(context).loading,
                ),
              ),
              Err() => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: constraints.maxHeight,
                    child: StateMessage(
                      icon: Icons.error_outline,
                      message: strings.accountUnreadable,
                      announce: true,
                      action: FilledButton(
                        onPressed: () => unawaited(refresh()),
                        child: Text(UiLocalizations.of(context).retry),
                      ),
                    ),
                  ),
                ],
              ),
              Ok(:final value) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(screenMargin(constraints.maxWidth)),
                children: _body(strings, value),
              ),
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _body(SeerrLocalizations strings, SeerrAccount account) {
    final granted = account.permissions;
    Widget may(String label, ServicePermission right) =>
        _Row(label: label, state: _State.of(strings, granted.contains(right)));
    Widget request(
      String label,
      ServicePermission right, {
      required bool offered,
    }) => offered
        ? may(label, right)
        : _Row(label: label, state: _State.notSetUp(strings));
    Widget approval(
      String label,
      ServicePermission request,
      ServicePermission right, {
      bool offered = true,
    }) => !offered
        ? _Row(label: label, state: _State.notSetUp(strings))
        : !granted.contains(request)
        ? _Row(label: label, state: _State.notApplicable(strings))
        : _Row(
            label: label,
            state: granted.contains(right)
                ? _State.good(strings.accountApprovedAtOnce)
                : _State.waits(strings.accountWaits),
          );
    final quota = account.quota;
    return [
      FactList([
        (
          strings.accountSignedInAs,
          account.name.isEmpty ? strings.accountNoName : account.name,
        ),
        (strings.accountKindTitle, _kindLabel(strings, account.kind)),
        (strings.accountSignInTitle, _signInLabel(strings, signIn)),
      ]),
      if (signIn == AuthKind.apiKey) _Notice(message: strings.accountKeyNotice),
      if (account.isAdministrator)
        _Row(
          label: strings.accountAdministrator,
          state: _State.good(strings.accountMay),
          showState: false,
        ),
      _Heading(strings.accountSectionRequests),
      request(
        strings.accountRequestMovies,
        ServicePermission.requestMovies,
        offered: true,
      ),
      request(
        strings.accountRequestSeries,
        ServicePermission.requestSeries,
        offered: true,
      ),
      request(
        strings.accountRequest4kMovies,
        ServicePermission.request4kMovies,
        offered: account.movie4kOffered,
      ),
      request(
        strings.accountRequest4kSeries,
        ServicePermission.request4kSeries,
        offered: account.series4kOffered,
      ),
      may(strings.accountManageRequests, ServicePermission.manageRequests),
      may(strings.accountViewRequests, ServicePermission.viewRequests),
      _Heading(strings.accountSectionApproval),
      approval(
        strings.accountApproveMovies,
        ServicePermission.requestMovies,
        ServicePermission.autoApproveMovies,
      ),
      approval(
        strings.accountApproveSeries,
        ServicePermission.requestSeries,
        ServicePermission.autoApproveSeries,
      ),
      approval(
        strings.accountApprove4kMovies,
        ServicePermission.request4kMovies,
        ServicePermission.autoApprove4kMovies,
        offered: account.movie4kOffered,
      ),
      approval(
        strings.accountApprove4kSeries,
        ServicePermission.request4kSeries,
        ServicePermission.autoApprove4kSeries,
        offered: account.series4kOffered,
      ),
      _Heading(strings.accountSectionIssues),
      may(strings.accountReportIssues, ServicePermission.reportIssues),
      may(strings.accountViewIssues, ServicePermission.viewIssues),
      _Row(
        label: strings.accountViewAllIssues,
        state: _State.of(strings, account.seesAllIssues),
      ),
      may(strings.accountManageIssues, ServicePermission.manageIssues),
      _Heading(strings.quotaTitle),
      FactList([
        (
          strings.quotaMovies,
          quota == null
              ? strings.accountQuotaUnreadable
              : _usage(strings, quota.movies),
        ),
        (
          strings.quotaSeries,
          quota == null
              ? strings.accountQuotaUnreadable
              : _usage(strings, quota.series),
        ),
      ]),
    ];
  }
}

String _usage(SeerrLocalizations strings, QuotaUsage? usage) =>
    usage == null ? strings.quotaNone : quotaLabel(strings, usage);

String _kindLabel(SeerrLocalizations strings, SeerrAccountKind kind) =>
    switch (kind) {
      SeerrAccountKind.local => strings.accountKindLocal,
      SeerrAccountKind.jellyfin => strings.accountKindJellyfin,
      SeerrAccountKind.emby => strings.accountKindEmby,
      SeerrAccountKind.plex => strings.accountKindPlex,
      SeerrAccountKind.unknown => strings.accountKindUnknown,
    };

String _signInLabel(SeerrLocalizations strings, AuthKind kind) =>
    switch (kind) {
      AuthKind.userPassword => strings.accountSignInPassword,
      AuthKind.mediaServerAccount => strings.accountSignInMediaServer,
      AuthKind.quickConnect => strings.accountSignInQuickConnect,
      AuthKind.apiKey || AuthKind.none => strings.accountSignInApiKey,
    };

class _State {
  const _State(this.text, this.icon, {required this.good});

  factory _State.of(SeerrLocalizations strings, bool allowed) => allowed
      ? _State.good(strings.accountMay)
      : _State(strings.accountMayNot, Icons.block, good: false);

  factory _State.good(String text) =>
      _State(text, Icons.check_circle_outline, good: true);

  factory _State.waits(String text) =>
      _State(text, Icons.schedule, good: false);

  factory _State.notApplicable(SeerrLocalizations strings) => _State(
    strings.accountNotApplicable,
    Icons.remove_circle_outline,
    good: false,
  );

  factory _State.notSetUp(SeerrLocalizations strings) =>
      _State(strings.accountNotSetUp, Icons.remove_circle_outline, good: false);

  final String text;

  final IconData icon;

  final bool good;
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.state, this.showState = true});

  final String label;

  final _State state;

  final bool showState;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = state.good
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MergeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(child: Icon(state.icon, color: color)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label),
                  if (showState)
                    Text(
                      state.text,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSecondaryContainer;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(child: Icon(Icons.info_outline, color: color)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    message,
                    style: theme.textTheme.bodyMedium?.copyWith(color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
