library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_tiles.dart';
import 'book_discover_rail.dart' show stateChip;
import 'series_discover_data.dart';

class SeriesFacetPage extends ConsumerWidget {
  const SeriesFacetPage({
    required this.instanceId,
    required this.kind,
    required this.name,
    super.key,
  });

  final String instanceId;

  final SeriesFacetKind kind;

  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final library = ref.watch(seriesLibraryProvider(instanceId));
    void retry() => ref.invalidate(seriesLibraryProvider(instanceId));
    final Widget body;
    switch (library) {
      case AsyncData(value: Ok(:final value)):
        final series = seriesOfFacet(value.series, kind, name);
        body = series.isEmpty
            ? StateMessage(
                icon: Icons.tv_outlined,
                message: strings.seriesFacetEmpty,
              )
            : _Grid(
                instanceId: instanceId,
                series: series,
                staleSince: value.staleSince,
                onRetry: retry,
              );
      case AsyncData(value: Err()) || AsyncError():
        body = StateMessage(
          icon: Icons.error_outline,
          message: strings.seriesLibraryFailed,
          action: TextButton(
            onPressed: retry,
            style: TextButton.styleFrom(
              minimumSize: const Size(seriesFacetTarget, seriesFacetTarget),
            ),
            child: Text(
              UiLocalizations.of(context).retry,
              semanticsLabel: strings.seriesRetryLibrary,
            ),
          ),
        );
      case _:
        body = Center(
          child: CircularProgressIndicator(
            semanticsLabel: UiLocalizations.of(context).loading,
          ),
        );
    }
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: body,
    );
  }
}

class _Grid extends ConsumerWidget {
  const _Grid({
    required this.instanceId,
    required this.series,
    required this.staleSince,
    required this.onRetry,
  });

  final String instanceId;

  final List<Series> series;

  final DateTime? staleSince;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final width = PosterCard.widthFor(MediaQuery.sizeOf(context).width);
    final height = PosterCard.heightFor(context, width: width);
    final artwork = ref
        .watch(scopeProvider)
        ?.instance(instanceId)
        ?.context
        .artwork;
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    return CustomScrollView(
      slivers: [
        SliverSafeArea(
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(margin, 16, margin, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strings.seriesFacetCount(series.length)),
                      if (staleSince case final stale?) ...[
                        ReadStamp(readAt: stale),
                        Text(strings.seriesLibraryOld),
                        TextButton(
                          onPressed: onRetry,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(
                              seriesFacetTarget,
                              seriesFacetTarget,
                            ),
                          ),
                          child: Text(
                            UiLocalizations.of(context).retry,
                            semanticsLabel: strings.seriesRetryLibrary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: margin),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: width + PosterCard.gap,
                    mainAxisExtent: height + PosterCard.gap,
                    crossAxisSpacing: PosterCard.gap,
                    mainAxisSpacing: PosterCard.gap,
                  ),
                  itemCount: series.length,
                  itemBuilder: (context, index) {
                    final item = series[index];
                    return Align(
                      alignment: AlignmentDirectional.topStart,
                      child: PosterCard(
                        kind: MediaKind.series,
                        images: item.images,
                        artwork: artwork,
                        title: item.title,
                        width: width,
                        chip: stateChip(context, item.state),
                        index: index,
                        count: series.length,
                        onTap: () =>
                            openItem(context, ref, item.ref, item.title),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
