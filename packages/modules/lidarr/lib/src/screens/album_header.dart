library;

import 'dart:async';
import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import '../lidarr_routes.dart';
import 'detail_parts.dart';
import 'labels.dart';
import 'lidarr_actions.dart';
import 'lidarr_actions_controller.dart';
import 'lidarr_sources.dart';

enum AlbumPrimary { search, downloading, downloaded, unreleased }

AlbumPrimary? albumPrimaryOf(Album album, {required bool canSearch}) =>
    switch (album.state) {
      ItemState.downloading => AlbumPrimary.downloading,
      ItemState.downloaded => AlbumPrimary.downloaded,
      ItemState.unreleased => AlbumPrimary.unreleased,
      ItemState.needsAttention ||
      ItemState.partial ||
      ItemState.unmonitored ||
      ItemState.missing => canSearch ? AlbumPrimary.search : null,
    };

String? sharedQuality(ViewState<List<Track>> tracks) {
  final read = switch (tracks) {
    ViewData(:final value) => value,
    ViewLoading() || ViewError() => null,
  };
  if (read == null) return null;
  final names = {for (final track in read) ?track.file?.quality?.name};
  return names.length == 1 && names.single.isNotEmpty ? names.single : null;
}

const albumCoverShare = 0.6;

const albumCoverMax = 320.0;

const _coverGap = 8.0;

class AlbumHeader extends ConsumerWidget {
  const AlbumHeader({
    required this.sources,
    required this.album,
    required this.tracks,
    required this.isStale,
    super.key,
  });

  final LidarrSources sources;

  final Album album;

  final ViewState<List<Track>> tracks;

  final bool isStale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = LidarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final target = MediaTarget(album.ref);
    final primary = albumPrimaryOf(
      album,
      canSearch: sources.commands.supports(CommandAction.search, target),
    );
    final searching =
        primary == AlbumPrimary.search &&
        ref.watch(
          lidarrActionsProvider((sources, target)).select(
            (state) => state.commands[CommandAction.search]?.busy ?? false,
          ),
        );
    final artist = album.parent;
    final year = album.releaseDate?.year;
    final facts = [
      if (album.albumType case final type?) albumTypeName(strings, type),
      if (year != null) NumberFormat('0', strings.localeName).format(year),
    ];
    final quality = sharedQuality(tracks);
    final action = switch (primary) {
      AlbumPrimary.search => TitleAction.button(
        label: strings.albumSearchForIt,
        icon: Icons.search,
        onPressed: isStale || searching
            ? null
            : () => unawaited(searchAlbum(context, ref, sources, album.ref)),
      ),
      AlbumPrimary.downloading => TitleAction.status(
        label: ui.stateDownloading,
        icon: ItemState.downloading.stateIcon,
        tone: ItemState.downloading.tone(context),
      ),
      AlbumPrimary.downloaded => TitleAction.status(
        label: quality == null
            ? ui.stateDownloaded
            : strings.albumDownloadedQuality(quality),
        icon: ItemState.downloaded.stateIcon,
        tone: ItemState.downloaded.tone(context),
      ),
      AlbumPrimary.unreleased => TitleAction.status(
        label: switch (album.releaseDate) {
          final date? => strings.albumComesOut(
            formatMonthDay(context, DateTime(date.year, date.month, date.day)),
          ),
          null => ui.stateUnreleased,
        },
        icon: ItemState.unreleased.stateIcon,
        tone: ItemState.unreleased.tone(context),
      ),
      null => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AlbumCover(sources: sources, album: album),
        TitleHeader(
          compact: true,
          title: album.title,
          factLine: facts.isEmpty ? null : facts.join(strings.separator),
          chips: [
            if (artist != null)
              _ArtistLink(
                name: album.parentTitle ?? strings.openArtist,
                onTap: () =>
                    unawaited(context.push<void>(itemRoute(artist).location)),
              ),
            if (primary == null || primary == AlbumPrimary.search)
              ItemStateLine(album.state),
          ],
          action: action,
        ),
      ],
    );
  }
}

class _ArtistLink extends StatelessWidget {
  const _ArtistLink({required this.name, required this.onTap});

  final String name;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: name,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.person_outline),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  name,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}

class AlbumCover extends StatelessWidget {
  const AlbumCover({required this.sources, required this.album, super.key});

  final LidarrSources sources;

  final Album album;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final side = min(constraints.maxWidth * albumCoverShare, albumCoverMax);
      final picture = album.images
          .where((image) => image.type == MediaImageType.cover)
          .firstOrNull;
      final source = picture == null
          ? null
          : artworkImageOf(context, sources.artwork, picture);
      final pixels = (side * MediaQuery.devicePixelRatioOf(context)).ceil();
      return SizedBox(
        width: double.infinity,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (source != null)
              Positioned.fill(
                child: ExcludeSemantics(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Opacity(
                      opacity: 0.35,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(
                          sigmaX: 24,
                          sigmaY: 24,
                          tileMode: TileMode.clamp,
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
              padding: const EdgeInsets.symmetric(vertical: _coverGap),
              child: Artwork(
                images: album.images,
                types: const [MediaImageType.cover],
                loader: sources.artwork,
                width: side,
                aspectRatio: 1,
                placeholder: Icons.album_outlined,
              ),
            ),
          ],
        ),
      );
    },
  );
}
