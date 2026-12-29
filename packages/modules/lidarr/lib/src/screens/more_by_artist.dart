library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import '../lidarr_routes.dart';
import 'album_covers.dart';
import 'lidarr_controllers.dart';
import 'lidarr_sources.dart';

const moreByLimit = 12;

const moreByTitleLines = 8;

List<Album> moreByArtist(List<Album> albums, ItemRef current) {
  final others = [
    for (final album in albums)
      if (album.ref != current) album,
  ]..sort(_newestFirst);
  return others.take(moreByLimit).toList();
}

int _newestFirst(Album a, Album b) {
  final byDate = switch ((a.releaseDate, b.releaseDate)) {
    (final first?, final second?) => second.compareTo(first),
    (null, null) => 0,
    (null, _) => 1,
    (_, null) => -1,
  };
  return byDate != 0 ? byDate : a.sortTitle.compareTo(b.sortTitle);
}

class MoreByArtist extends ConsumerWidget {
  const MoreByArtist({required this.sources, required this.album, super.key});

  final LidarrSources sources;

  final Album album;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artist = album.parent;
    if (artist == null) return const SizedBox.shrink();
    final view = ref.watch(albumsProvider((sources, artist)));
    final others = switch (view) {
      ViewData(:final value, :final staleness)
          when staleness?.failure == null =>
        moreByArtist(value, album.ref),
      ViewData() || ViewLoading() || ViewError() => const <Album>[],
    };
    if (others.isEmpty) return const SizedBox.shrink();
    final strings = LidarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final name = album.parentTitle;
    return Padding(
      padding: const EdgeInsets.only(top: SectionSpacing.betweenSections),
      child: PosterRail(
        key: const ValueKey('more-by-artist'),
        title: name == null
            ? strings.moreByThisArtist
            : strings.moreByArtist(name),
        itemCount: others.length,
        titleLines: moreByTitleLines,
        withReason: true,
        square: true,
        onSeeAll: () => unawaited(
          GoRouter.of(context).push<void>(itemRoute(artist).location),
        ),
        itemBuilder: (context, index, width) {
          final other = others[index];
          return PosterCard(
            key: ValueKey(('more-by-album', other.ref.remoteId)),
            kind: MediaKind.album,
            images: other.images,
            artwork: sources.artwork,
            title: other.title,
            width: width,
            square: true,
            reason: albumCoverYear(context, other),
            chip: PosterChip(
              icon: other.state.stateIcon,
              label: other.state.stateLabel(ui),
              color: ItemStateColors.dark.of(other.state).accent,
            ),
            index: index,
            count: others.length,
            onTap: () => unawaited(
              GoRouter.of(context).push<void>(itemRoute(other.ref).location),
            ),
          );
        },
      ),
    );
  }
}
