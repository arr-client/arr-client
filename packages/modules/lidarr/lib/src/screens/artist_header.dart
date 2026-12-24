library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import 'lidarr_actions.dart';
import 'lidarr_actions_controller.dart';
import 'lidarr_sources.dart';

const _posterFromWidth = 360.0;

enum ArtistPrimary { search, downloading, upToDate, unreleased }

ArtistPrimary? artistPrimaryOf(
  Artist artist, {
  required bool canSearch,
  bool hasMissingAlbums = false,
}) => switch (artist.state) {
  ItemState.downloading => ArtistPrimary.downloading,
  ItemState.downloaded => ArtistPrimary.upToDate,
  ItemState.unreleased => ArtistPrimary.unreleased,
  ItemState.needsAttention ||
  ItemState.partial ||
  ItemState.missing => canSearch ? ArtistPrimary.search : null,
  ItemState.unmonitored =>
    canSearch && hasMissingAlbums ? ArtistPrimary.search : null,
};

bool? hasMissingAlbums(ViewState<List<Album>> albums) => switch (albums) {
  ViewData(:final value) => value.any(
    (album) =>
        album.state == ItemState.missing || album.state == ItemState.partial,
  ),
  ViewLoading() || ViewError() => null,
};

int? downloadingAlbumCount(ViewState<List<Album>> albums) => switch (albums) {
  ViewData(:final value) =>
    value.where((album) => album.state == ItemState.downloading).length,
  ViewLoading() || ViewError() => null,
};

MediaImage? _firstOf(List<MediaImage> images, List<MediaImageType> types) =>
    [for (final type in types) ...images.where((image) => image.type == type)]
        .firstOrNull;

class ArtistHeader extends ConsumerWidget {
  const ArtistHeader({
    required this.sources,
    required this.artist,
    required this.albums,
    required this.isStale,
    super.key,
  });

  final LidarrSources sources;
  final Artist artist;
  final ViewState<List<Album>> albums;
  final bool isStale;

  static bool offersSearch(
    LidarrSources sources,
    Artist artist,
    ViewState<List<Album>> albums,
  ) =>
      artistPrimaryOf(
        artist,
        canSearch: sources.commands.supports(
          CommandAction.search,
          MediaTarget(artist.ref),
        ),
        hasMissingAlbums: hasMissingAlbums(albums) ?? false,
      ) ==
      ArtistPrimary.search;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = LidarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final target = MediaTarget(artist.ref);
    final key = (sources, target);
    final primary = artistPrimaryOf(
      artist,
      canSearch: sources.commands.supports(CommandAction.search, target),
      hasMissingAlbums: hasMissingAlbums(albums) ?? false,
    );
    final searching = primary == ArtistPrimary.search
        ? ref.watch(
            lidarrActionsProvider(key)
                .select((state) => state.commands[CommandAction.search]?.busy),
          )
        : null;
    final count = downloadingAlbumCount(albums);
    String read(String status) =>
        isStale ? strings.statusAsLastRead(status) : status;
    final action = switch (primary) {
      ArtistPrimary.search => TitleAction.button(
        label: strings.searchMissingAlbums,
        icon: Icons.search,
        onPressed: isStale || (searching ?? false)
            ? null
            : () => unawaited(
                startCommand(context, ref, key, CommandAction.search),
              ),
      ),
      ArtistPrimary.downloading => TitleAction.status(
        label: read(
          count != null && count > 0
              ? strings.artistDownloadingAlbums(count)
              : ui.stateDownloading,
        ),
        icon: ItemState.downloading.stateIcon,
        tone: ItemState.downloading.tone(context),
      ),
      ArtistPrimary.upToDate => TitleAction.status(
        label: read(strings.artistUpToDate),
        icon: ItemState.downloaded.stateIcon,
        tone: ItemState.downloaded.tone(context),
      ),
      ArtistPrimary.unreleased => TitleAction.status(
        label: read(ui.stateUnreleased),
        icon: ItemState.unreleased.stateIcon,
        tone: ItemState.unreleased.tone(context),
      ),
      null => null,
    };
    final backdropImage = _firstOf(artist.images, const [
      MediaImageType.fanart,
      MediaImageType.banner,
    ]);
    final backdrop = backdropImage == null
        ? null
        : artworkImageOf(context, sources.artwork, backdropImage);
    final oneDecimal = NumberFormat.decimalPatternDigits(
      locale: strings.localeName,
      decimalDigits: 1,
    );
    final rating = artist.ratings.firstOrNull;
    final lastYear = artist.lastAlbum?.year;
    final facts = [
      ?artist.artistType,
      if (artist.genres.isNotEmpty)
        artist.genres.take(2).join(strings.listSeparator),
      if (lastYear != null)
        strings.artistLastAlbumYear(
          NumberFormat('0', strings.localeName).format(lastYear),
        ),
    ];
    return TitleHeader(
      title: artist.title,
      backdrop: backdrop,
      poster: MediaQuery.sizeOf(context).width < _posterFromWidth
          ? null
          : ArtworkPoster(
              kind: MediaKind.artist,
              images: artist.images,
              artwork: sources.artwork,
              width: TitleHeader.posterWidth,
              title: artist.title,
              icon: Icons.person_outline,
              full: true,
            ),
      factLine: [
        if (facts.isNotEmpty) facts.join(strings.separator),
        if (artist.sizeOnDisk > 0)
          strings.sizeOnDisk(formatBytes(context, artist.sizeOnDisk)),
      ].join('\n'),
      rating: rating == null
          ? null
          : '${strings.ratingFact} ${oneDecimal.format(rating.value)}',
      chips: [ItemStateLine(artist.state)],
      action: action,
    );
  }
}
