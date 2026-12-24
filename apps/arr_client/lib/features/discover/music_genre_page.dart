library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_tiles.dart';
import 'music_discover_data.dart';
import 'music_discover_parts.dart';

class MusicGenrePage extends ConsumerWidget {
  const MusicGenrePage({
    required this.instanceId,
    required this.genre,
    super.key,
  });

  final String instanceId;

  final String genre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final library = ref.watch(musicLibraryProvider(instanceId));
    void retry() => ref.invalidate(musicLibraryProvider(instanceId));
    final Widget body;
    switch (library) {
      case AsyncData(value: Ok(:final value)):
        final artists = artistsOfGenre(value.artists, genre);
        body = artists.isEmpty
            ? StateMessage(
                icon: Icons.library_music_outlined,
                message: strings.musicGenreEmpty,
              )
            : _Grid(
                instanceId: instanceId,
                artists: artists,
                staleSince: value.staleSince,
                onRetry: retry,
              );
      case AsyncData(value: Err()) || AsyncError():
        body = StateMessage(
          icon: Icons.error_outline,
          message: strings.musicLibraryFailed,
          action: TextButton(
            onPressed: retry,
            style: TextButton.styleFrom(
              minimumSize: const Size(musicTarget, musicTarget),
            ),
            child: Text(
              UiLocalizations.of(context).retry,
              semanticsLabel: strings.musicRetryGenres,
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
      appBar: AppBar(title: Text(genre)),
      body: body,
    );
  }
}

class _Grid extends ConsumerWidget {
  const _Grid({
    required this.instanceId,
    required this.artists,
    required this.staleSince,
    required this.onRetry,
  });

  final String instanceId;

  final List<Artist> artists;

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
                      Text(strings.musicGenreArtistsCount(artists.length)),
                      if (staleSince != null)
                        MusicNotice(
                          message: strings.musicLibraryOld,
                          staleSince: staleSince,
                          retryLabel: strings.musicRetryGenres,
                          onRetry: onRetry,
                        ),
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
                  itemCount: artists.length,
                  itemBuilder: (context, index) {
                    final artist = artists[index];
                    return Align(
                      alignment: AlignmentDirectional.topStart,
                      child: PosterCard(
                        kind: MediaKind.artist,
                        images: artist.images,
                        artwork: artwork,
                        title: artist.title,
                        width: width,
                        chip: PosterChip(
                          icon: Icons.check_circle_outline,
                          label: strings.musicInLibrary,
                        ),
                        index: index,
                        count: artists.length,
                        onTap: () =>
                            openItem(context, ref, artist.ref, artist.title),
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
