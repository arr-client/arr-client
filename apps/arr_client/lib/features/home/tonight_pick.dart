library;

import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/service_answer.dart';

List<({String instanceId, CalendarEvent event})> pickEvents(
  ServiceAnswers<CalendarEvent>? answers,
) => [
  if (answers != null)
    for (final answer in answers)
      for (final event in answer.value ?? const <CalendarEvent>[])
        (instanceId: answer.instanceId, event: event),
];

List<({String instanceId, ImportedItem item})> pickImports(
  ServiceAnswers<ImportedItem>? answers,
) => [
  if (answers != null)
    for (final answer in answers)
      for (final item in answer.value ?? const <ImportedItem>[])
        (instanceId: answer.instanceId, item: item),
];

String tonightReasonText(BuildContext context, TonightPick pick) {
  final strings = AppLocalizations.of(context);
  return switch (pick.reason) {
    TonightReason.newEpisode => strings.homeHeroReasonNewEpisode,
    TonightReason.arrivedToday => strings.homeHeroReasonArrivedToday,
    TonightReason.arrivedYesterday => strings.homeHeroReasonArrivedYesterday,
    TonightReason.airsTonight =>
      pick.at == null
          ? strings.homeHeroReasonAirsTonight
          : strings.homeHeroReasonAirsTonightAt(formatTime(context, pick.at!)),
    TonightReason.airedToday => strings.homeHeroReasonAiredToday,
    TonightReason.releasesToday => strings.homeHeroReasonReleasesToday,
    TonightReason.outDownloaded => strings.homeHeroReasonOutDownloaded,
    TonightReason.stillDownloading => strings.homeHeroReasonStillDownloading,
    TonightReason.addedDaysAgo => strings.homeHeroReasonAdded(pick.days),
    TonightReason.outThisWeek => strings.homeHeroReasonOutThisWeek,
  };
}

class _AlbumCover extends StatelessWidget {
  const _AlbumCover({required this.pick, required this.artwork});

  final TonightPick pick;

  final ArtworkLoader? artwork;

  static const share = 0.55;

  static const maxSide = 320.0;

  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) {
    final loader = artwork;
    final dark = CinemaColors.dark;
    final cover = _of(pick.images, MediaImageType.cover);
    final source = loader == null || cover == null
        ? null
        : artworkImageOf(context, loader, cover);
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = min(constraints.maxWidth * share, maxSide);
        final pixels = (side * MediaQuery.devicePixelRatioOf(context)).ceil();
        return ColoredBox(
          color: dark.raised,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (source != null)
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: ClipRect(
                      child: Opacity(
                        opacity: 0.4,
                        child: ImageFiltered(
                          imageFilter: ImageFilter.blur(
                            sigmaX: TitleHeader.blurSigma,
                            sigmaY: TitleHeader.blurSigma,
                            tileMode: TileMode.mirror,
                          ),
                          child: Image(
                            image: ResizeImage(
                              source,
                              width: pixels,
                              policy: ResizeImagePolicy.fit,
                            ),
                            fit: BoxFit.cover,
                            excludeFromSemantics: true,
                            gaplessPlayback: true,
                            errorBuilder: (context, error, stackTrace) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: _gap),
                child: SizedBox(
                  width: side,
                  height: side,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: ArtworkPoster(
                      kind: MediaKind.album,
                      images: pick.images,
                      artwork: loader,
                      width: side,
                      full: true,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AlbumDetails extends StatelessWidget {
  const _AlbumDetails({
    required this.title,
    required this.reason,
    required this.action,
    required this.onOpen,
    super.key,
  });

  final String title;

  final String reason;

  final String action;

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final cinema = CinemaColors.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        PosterRail.margin,
        8,
        PosterRail.margin,
        8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            container: true,
            child: Text(title, style: CinemaText.railHeading(context)),
          ),
          const SizedBox(height: 4),
          Text(reason, style: CinemaText.reason(context)),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    backgroundColor: cinema.accent,
                    foregroundColor: cinema.canvas,
                  ),
                  onPressed: onOpen,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const ExcludeSemantics(child: Icon(Icons.arrow_forward)),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(action, textAlign: TextAlign.center),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

MediaImage? _of(List<MediaImage> images, MediaImageType type) =>
    images.where((image) => image.type == type).firstOrNull;

class TonightHero extends StatelessWidget {
  const TonightHero({
    required this.pick,
    required this.artwork,
    required this.readAt,
    required this.onOpen,
    required this.onMore,
    this.moreKey,
    super.key,
  });

  final TonightPick pick;

  final ArtworkLoader? artwork;

  final DateTime? readAt;

  final VoidCallback onOpen;

  final VoidCallback onMore;

  final Key? moreKey;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final loader = artwork;
    final album = pick.itemRef.kind == MediaKind.album;
    final fanart = album ? null : _of(pick.images, MediaImageType.fanart);
    final backdrop = loader == null || fanart == null
        ? null
        : artworkImageOf(context, loader, fanart);
    final posterImage = _of(pick.images, MediaImageType.poster);
    final hasPoster =
        !album &&
        backdrop == null &&
        loader != null &&
        posterImage != null &&
        artworkImageOf(context, loader, posterImage) != null;
    final stamp = readAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (album) ...[
          _AlbumCover(pick: pick, artwork: loader),
          _AlbumDetails(
            key: ValueKey(('hero', pick.instanceId, pick.itemRef)),
            title: pick.title,
            reason: tonightReasonText(context, pick),
            action: strings.homeHeroOpenAlbum,
            onOpen: onOpen,
          ),
        ] else
          TitleHeader(
            key: ValueKey(('hero', pick.instanceId, pick.itemRef)),
            title: pick.title,
            backdrop: backdrop,
            bleed: true,
            inset: PosterRail.margin,
            compact: true,
            poster: hasPoster
                ? ArtworkPoster(
                    kind: pick.itemRef.kind,
                    images: pick.images,
                    artwork: loader,
                    width: TitleHeader.posterWidth,
                    full: true,
                  )
                : null,
            factLine: tonightReasonText(context, pick),
            action: TitleAction.button(
              label: strings.homeHeroOpen,
              icon: Icons.arrow_forward,
              onPressed: onOpen,
            ),
          ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            PosterRail.margin - 8,
            0,
            PosterRail.margin,
            0,
          ),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              TextButton(
                key: moreKey,
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: onMore,
                child: Text(strings.homeHeroMorePicks),
              ),
              if (stamp != null) ReadStamp(readAt: stamp),
            ],
          ),
        ),
      ],
    );
  }
}
