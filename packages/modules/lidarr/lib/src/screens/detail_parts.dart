library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import 'labels.dart';
import 'quiet_read.dart';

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
          tooltip: LidarrLocalizations.of(context).refresh,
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
              sliver: sliver is DetailBleed
                  ? sliver
                  : SliverPadding(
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

class DetailBleed extends StatelessWidget {
  const DetailBleed({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(child: child);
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

const coverWidth = 112.0;

class CoverBeside extends StatelessWidget {
  const CoverBeside({required this.cover, required this.child, super.key});

  final Widget cover;

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        constraints.maxWidth - coverWidth - 16 >=
            MediaQuery.textScalerOf(context).scale(160)
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              cover,
              const SizedBox(width: 16),
              Expanded(child: child),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [cover, const SizedBox(height: 16), child],
          ),
  );
}

class Artwork extends StatelessWidget {
  const Artwork({
    required this.images,
    required this.types,
    required this.loader,
    required this.width,
    required this.aspectRatio,
    this.placeholder,
    super.key,
  });

  final List<MediaImage> images;

  final List<MediaImageType> types;

  final ArtworkLoader loader;

  final double width;

  final double aspectRatio;

  final IconData? placeholder;

  @override
  Widget build(BuildContext context) {
    final picture = [
      for (final type in types) ...images.where((image) => image.type == type),
    ].firstOrNull;
    final source = picture == null
        ? null
        : artworkImageOf(context, loader, picture);
    final icon = placeholder;
    if (source == null && icon == null) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final fallback = icon == null
        ? const SizedBox.shrink()
        : ColoredBox(
            color: colors.surfaceContainerHighest,
            child: Center(
              child: ExcludeSemantics(
                child: Icon(icon, color: colors.onSurfaceVariant),
              ),
            ),
          );
    Widget child = fallback;
    if (source != null) {
      final image = ResizeImage(
        source,
        width: (width * MediaQuery.devicePixelRatioOf(context)).ceil(),
        policy: ResizeImagePolicy.fit,
      );
      child = Image(
        image: image,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        gaplessPlayback: true,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
            frame == null && !wasSynchronouslyLoaded ? fallback : child,
        errorBuilder: (context, error, stackTrace) {
          unawaited(image.evict());
          return fallback;
        },
      );
    }
    return SizedBox(
      width: width,
      height: width / aspectRatio,
      child: ClipRRect(borderRadius: BorderRadius.circular(8), child: child),
    );
  }
}

class ExpandableOverview extends StatefulWidget {
  const ExpandableOverview(this.text, {this.collapsedLines = 3, super.key});

  final String text;

  final int collapsedLines;

  @override
  State<ExpandableOverview> createState() => _ExpandableOverviewState();
}

class _ExpandableOverviewState extends State<ExpandableOverview> {
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    final style = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          textDirection: Directionality.of(context),
          textScaler: scaler,
          maxLines: widget.collapsedLines,
        )..layout(maxWidth: constraints.maxWidth);
        final overflows = painter.didExceedMaxLines;
        painter.dispose();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.text,
              maxLines: _expanded || !overflows ? null : widget.collapsedLines,
              overflow: _expanded ? TextOverflow.clip : TextOverflow.ellipsis,
            ),
            if (overflows)
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(
                  _expanded ? strings.overviewLess : strings.overviewMore,
                ),
              ),
          ],
        );
      },
    );
  }
}

const _shownEvents = 5;

class HistorySection extends StatelessWidget {
  const HistorySection({
    required this.history,
    required this.isLoading,
    required this.onRetry,
    required this.onShowAll,
    this.albumOf,
    super.key,
  });

  final Result<ResultPage<HistoryEvent>, ServiceFailure>? history;

  final bool isLoading;

  final VoidCallback onRetry;

  final VoidCallback onShowAll;

  final String? Function(ItemRef ref)? albumOf;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(strings.history),
        ...switch (history) {
          Ok(:final value) when value.items.isEmpty => [
            Text(strings.noHistory),
          ],
          Ok(:final value) => [
            for (final event in value.items.take(_shownEvents))
              _event(context, strings, event),
            if (value.items.length > _shownEvents || value.hasMore)
              TextButton(
                onPressed: onShowAll,
                child: Text(strings.showAllHistory),
              ),
          ],
          Err(:final error) when !isLoading => [
            QuietReadFailure(
              heading: quietHeading(strings, error, strings.historyFailed),
              failure: error,
              retryLabel: strings.retryHistory,
              onRetry: onRetry,
            ),
          ],
          _ => [LinearProgressIndicator(semanticsLabel: strings.history)],
        },
      ],
    );
  }

  Widget _event(
    BuildContext context,
    LidarrLocalizations strings,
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
          if (item != null) ?albumOf?.call(item),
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
