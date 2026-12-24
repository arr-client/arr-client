import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';

class QuietReadScaffold<T> extends StatelessWidget {
  const QuietReadScaffold({
    required this.state,
    required this.builder,
    required this.onRetry,
    required this.itemId,
    this.now,
    super.key,
  });

  final ViewState<T> state;

  final Widget Function(BuildContext context, T value, {required bool isStale})
  builder;

  final VoidCallback onRetry;

  final Object itemId;

  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final current = state;
    if (current case ViewData(:final value, :final staleness)
        when staleness?.failure is! NotFound) {
      return LayoutBuilder(
        builder: (context, constraints) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: constraints.maxHeight / 2),
              child: staleness == null
                  ? const SizedBox.shrink()
                  : SingleChildScrollView(
                      primary: false,
                      child: _QuietStale(
                        staleness: staleness,
                        onRetry: onRetry,
                        now: now,
                      ),
                    ),
            ),
            Expanded(
              child: builder(context, value, isStale: staleness != null),
            ),
          ],
        ),
      );
    }
    return StateScaffold<T>(
      state: current,
      itemId: itemId,
      onRetry: onRetry,
      builder: builder,
    );
  }
}

class _QuietStale extends StatelessWidget {
  const _QuietStale({
    required this.staleness,
    required this.onRetry,
    required this.now,
  });

  final Staleness staleness;

  final VoidCallback onRetry;

  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = CinemaColors.of(context).textMuted;
    final failure = staleness.failure;
    final body = LayoutBuilder(
      builder: (context, constraints) => Padding(
        padding: EdgeInsets.symmetric(
          horizontal: screenMargin(constraints.maxWidth),
          vertical: 4,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReadStamp(readAt: staleness.fetchedAt, now: now),
            const SizedBox(height: 4),
            Text(
              strings.savedReadOnly,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            if (failure != null)
              QuietFailure(
                lead: strings.pageNotRead,
                failure: failure,
                retryLabel: UiLocalizations.of(context).retry,
                onRetry: onRetry,
              ),
          ],
        ),
      ),
    );
    return failure == null
        ? body
        : AutoRetry(failure: failure, onRetry: onRetry, child: body);
  }
}

class QuietFailure extends StatelessWidget {
  const QuietFailure({
    required this.lead,
    required this.failure,
    required this.retryLabel,
    required this.onRetry,
    super.key,
  });

  final String lead;

  final ServiceFailure failure;

  final String retryLabel;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = CinemaColors.of(context).textMuted;
    final style = theme.textTheme.bodyMedium?.copyWith(color: muted);
    final strings = LidarrLocalizations.of(context);
    final heading = switch (failure) {
      AuthFailed() => strings.readNeedsSignIn,
      Forbidden() => strings.readForbidden,
      PermissionDenied() => strings.readNeedsPermission,
      Unreachable() || DnsFailure() => strings.readNotReachable,
      _ => lead,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: ExcludeSemantics(
                child: Icon(Icons.cloud_off, size: 16, color: muted),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(heading, style: style),
                    Text(failureMessage(context, failure), style: style),
                  ],
                ),
              ),
            ),
          ],
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: onRetry,
            child: Text(retryLabel),
          ),
        ),
      ],
    );
  }
}
