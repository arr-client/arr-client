library;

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
  };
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
    final fanart = _of(pick.images, MediaImageType.fanart);
    final backdrop = loader == null || fanart == null
        ? null
        : artworkImageOf(context, loader, fanart);
    final posterImage = _of(pick.images, MediaImageType.poster);
    final hasPoster =
        backdrop == null &&
        loader != null &&
        posterImage != null &&
        artworkImageOf(context, loader, posterImage) != null;
    final stamp = readAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
