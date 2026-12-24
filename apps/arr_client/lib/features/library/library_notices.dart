import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'library_source.dart';
import 'library_state.dart';

class LibraryNotices extends StatelessWidget {
  const LibraryNotices({
    required this.state,
    required this.onRetry,
    this.now,
    super.key,
  });

  final LibraryState state;

  final ValueChanged<String> onRetry;

  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final several = state.sources.length > 1;
    final shown = state.shown;
    final refreshing = [
      for (final source in shown)
        if (source.isLoading && source.fetchedAt != null) source,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (refreshing.isNotEmpty)
          _QuietStamp(
            key: const ValueKey('refreshing'),
            name: several && refreshing.length == 1
                ? refreshing.single.name
                : null,
            readAt: _oldest(refreshing),
            now: now,
          ),
        for (final source in shown)
          if (source.failure case final failure? when !source.isLoading)
            if (source.fetchedAt case final fetchedAt?)
              _QuietStamp(
                key: ValueKey('stale ${source.id}'),
                name: several ? source.name : null,
                readAt: fetchedAt,
                failure: failure,
                onRetry: () => onRetry(source.id),
                now: now,
              )
            else
              _FailureNotice(
                key: ValueKey('failed ${source.id}'),
                name: several ? source.name : null,
                failure: failure,
                onRetry: () => onRetry(source.id),
              )
          else if (several && source.isLoading && source.entries == null)
            _LoadingNotice(
              key: ValueKey('loading ${source.id}'),
              name: source.name,
            ),
      ],
    );
  }

  static DateTime _oldest(List<LibrarySource> sources) => sources
      .map((source) => source.fetchedAt!)
      .reduce((a, b) => a.isBefore(b) ? a : b);
}

class _QuietStamp extends StatelessWidget {
  const _QuietStamp({
    required this.readAt,
    this.name,
    this.failure,
    this.onRetry,
    this.now,
    super.key,
  });

  final String? name;
  final DateTime readAt;
  final ServiceFailure? failure;
  final VoidCallback? onRetry;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cinema = CinemaColors.of(context);
    final failure = this.failure;
    final stamp = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 4,
      children: [
        if (name case final name?)
          Text(
            name,
            style: theme.textTheme.labelMedium?.copyWith(color: cinema.text),
          ),
        ReadStamp(readAt: readAt, now: now),
      ],
    );
    final body = LayoutBuilder(
      builder: (context, constraints) => Padding(
        padding: EdgeInsets.symmetric(
          horizontal: screenMargin(constraints.maxWidth),
          vertical: 4,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            stamp,
            if (failure != null)
              _QuietFailure(failure: failure, onRetry: onRetry!),
          ],
        ),
      ),
    );
    return failure == null
        ? body
        : AutoRetry(failure: failure, onRetry: onRetry!, child: body);
  }
}

class _QuietFailure extends StatelessWidget {
  const _QuietFailure({required this.failure, required this.onRetry});

  final ServiceFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = CinemaColors.of(context).textMuted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(Icons.cloud_off, size: 16, color: muted),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  failureMessage(context, failure),
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
              ),
            ),
          ],
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: onRetry,
            child: Text(UiLocalizations.of(context).retry),
          ),
        ),
      ],
    );
  }
}

class _FailureNotice extends StatelessWidget {
  const _FailureNotice({
    required this.failure,
    required this.onRetry,
    this.name,
    super.key,
  });

  final String? name;
  final ServiceFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AutoRetry(
      failure: failure,
      onRetry: onRetry,
      child: LayoutBuilder(
        builder: (context, constraints) => Padding(
          padding: EdgeInsets.symmetric(
            horizontal: screenMargin(constraints.maxWidth),
            vertical: 8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (name case final name?)
                Text(name, style: theme.textTheme.titleSmall),
              _QuietFailure(failure: failure, onRetry: onRetry),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadingNotice extends StatelessWidget {
  const _LoadingNotice({required this.name, super.key});

  final String name;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Padding(
      padding: EdgeInsets.symmetric(
        horizontal: screenMargin(constraints.maxWidth),
        vertical: 8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(AppLocalizations.of(context).libraryLoadingService(name)),
          const SizedBox(height: 4),
          const LinearProgressIndicator(),
        ],
      ),
    ),
  );
}
