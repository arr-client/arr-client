library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import 'labels.dart';

class DetailPage extends StatelessWidget {
  const DetailPage({
    required this.title,
    required this.onRefresh,
    required this.body,
    this.menu,
    this.share,
    super.key,
  });

  final String title;

  final Future<void> Function() onRefresh;

  final Widget? menu;

  final ShareTitle? share;

  final Widget body;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: SonarrLocalizations.of(context).refresh,
          onPressed: () => unawaited(onRefresh()),
        ),
        if (share case final share?) ShareTitleButton(share),
        ?menu,
      ],
    ),
    body: RefreshIndicator(onRefresh: onRefresh, child: body),
  );
}

class DetailScroll extends StatelessWidget {
  const DetailScroll({required this.slivers, super.key});

  final List<Widget> slivers;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final margin = screenMargin(constraints.maxWidth);
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          for (final sliver in slivers)
            SliverSafeArea(
              top: false,
              bottom: false,
              sliver: SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: margin),
                sliver: sliver,
              ),
            ),
          SliverPadding(
            padding: EdgeInsets.only(
              bottom: margin + MediaQuery.paddingOf(context).bottom,
            ),
          ),
        ],
      );
    },
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

const _shownEvents = 5;

class HistorySection extends StatelessWidget {
  const HistorySection({
    required this.history,
    required this.isLoading,
    required this.onRetry,
    this.onShowAll,
    this.limit = _shownEvents,
    this.titled = true,
    this.episodeOf,
    super.key,
  });

  final Result<ResultPage<HistoryEvent>, ServiceFailure>? history;

  final bool isLoading;

  final VoidCallback onRetry;

  final VoidCallback? onShowAll;

  final int limit;

  final bool titled;

  final String? Function(ItemRef ref)? episodeOf;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (titled) SectionTitle(strings.history),
        ...switch (history) {
          Ok(:final value) when value.items.isEmpty => [
            Text(strings.noHistory),
          ],
          Ok(:final value) => [
            for (final event in value.items.take(limit))
              _event(context, strings, event),
            if (onShowAll != null &&
                (value.items.length > limit || value.hasMore))
              TextButton(
                onPressed: onShowAll,
                child: Text(strings.showAllHistory),
              ),
          ],
          Err(:final error) when !isLoading => [
            Text(strings.historyFailed),
            Text(failureMessage(context, error)),
            TextButton(onPressed: onRetry, child: Text(strings.retryHistory)),
          ],
          _ => [LinearProgressIndicator(semanticsLabel: strings.history)],
        },
      ],
    );
  }

  Widget _event(
    BuildContext context,
    SonarrLocalizations strings,
    HistoryEvent event,
  ) {
    final look = eventLook(strings, event.eventType);
    final item = event.itemRef;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(look.icon),
      title: Text(
        [
          look.label,
          if (item != null) ?episodeOf?.call(item),
        ].join(strings.separator),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (event.sourceTitle.isNotEmpty) Text(event.sourceTitle),
          Text(
            strings.dateAndTime(
              formatDay(context, event.date),
              formatTime(context, event.date),
            ),
          ),
        ],
      ),
    );
  }
}
