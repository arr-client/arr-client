import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import 'album_changes.dart';
import 'album_header.dart';
import 'album_track_row.dart';
import 'detail_parts.dart';
import 'labels.dart';
import 'lidarr_actions.dart';
import 'lidarr_actions_controller.dart';
import 'lidarr_controllers.dart';
import 'lidarr_sources.dart';
import 'more_by_artist.dart';
import 'quiet_read.dart';
import 'tracks_on_disk.dart';

class AlbumScreen extends ConsumerWidget {
  const AlbumScreen({required this.sources, required this.albumId, super.key});

  final LidarrSources sources;

  final int albumId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = sources.album(albumId);
    final key = (sources, item);
    final state = ref.watch(albumProvider(key));
    final tracks = ref.watch(tracksProvider(key));
    final shown = switch ((state, tracks)) {
      (
        ViewData(:final value, staleness: final own),
        ViewData(staleness: final ofTracks?),
      )
          when own == null || own.failure == null && ofTracks.failure != null =>
        ViewData(value, staleness: ofTracks),
      _ => state,
    };

    Future<void> refresh() async {
      ref.invalidate(historyProvider(key));
      final artist = switch (state) {
        ViewData(:final value) => value.parent,
        ViewLoading() || ViewError() => null,
      };
      await Future.wait([
        ref.read(albumProvider(key).notifier).refresh(),
        ref.read(tracksProvider(key).notifier).refresh(),
        if (artist != null)
          ref.read(albumsProvider((sources, artist)).notifier).refresh(),
      ]);
    }

    return LidarrActionsScope(
      sources: sources,
      target: MediaTarget(item),
      child: DetailPage(
        title: switch (state) {
          ViewData(:final value) => value.title,
          ViewLoading() || ViewError() => '',
        },
        onRefresh: refresh,
        share: switch (shown) {
          ViewData(:final value, :final staleness)
              when staleness?.failure is! NotFound =>
            ShareTitle.ofAlbum(value),
          _ => null,
        },
        menu: switch (shown) {
          ViewData(:final staleness) when staleness?.failure is! NotFound =>
            LidarrMenu(
              sources: sources,
              item: item,
              isStale: staleness != null,
            ),
          _ => null,
        },
        body: StateScaffold<Album>(
          state: shown,
          itemId: item,
          quietStale: true,
          quietHeadingOf: quietPageHeading,
          quietRereadBar: false,
          onRetry: () => unawaited(refresh()),
          builder: (context, album, {required isStale}) => _AlbumBody(
            sources: sources,
            album: album,
            tracks: tracks,
            isStale: isStale,
            onRetry: () => unawaited(refresh()),
          ),
        ),
      ),
    );
  }
}

class _AlbumBody extends ConsumerWidget {
  const _AlbumBody({
    required this.sources,
    required this.album,
    required this.tracks,
    required this.isStale,
    required this.onRetry,
  });

  final LidarrSources sources;
  final Album album;
  final ViewState<List<Track>> tracks;
  final bool isStale;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = LidarrLocalizations.of(context);
    final key = (sources, album.ref);
    final history = ref.watch(historyProvider(key));
    final artist = album.parent;
    final overview = album.overview;
    final target = MediaTarget(album.ref);
    final busy = ref.watch(
      lidarrActionsProvider((sources, target)).select((state) => state.busy),
    );
    final screen = context;
    final locked = isStale || busy;
    final facts = _facts(context, strings);
    final total = album.totalTrackCount > 0
        ? album.totalTrackCount
        : album.trackCount;

    return DetailScroll(
      slivers: [
        SliverList.list(
          children: [
            AlbumHeader(
              sources: sources,
              album: album,
              tracks: tracks,
              isStale: isStale,
            ),
            DetailSlot(
              DetailSlotName.downloadProgress,
              item: album.ref,
              parent: artist,
            ),
          ],
        ),
        ..._tracks(
          context,
          strings,
          onChangeQuality: locked
              ? null
              : (track, file) => unawaited(
                  changeTrackQuality(screen, ref, sources, track, file),
                ),
          onDelete: locked
              ? null
              : (track, file) => unawaited(
                  deleteTrackFile(screen, ref, sources, track, file),
                ),
        ),
        SliverList.list(
          children: [
            if (total > 0) ...[
              SectionTitle(strings.albumFilesTitle),
              TracksOnDisk(files: album.trackFileCount, tracks: total),
            ],
            AlbumUpgradeLine(
              sources: sources,
              album: album,
              tracks: tracks,
              isStale: isStale,
            ),
            const SizedBox(height: 16),
            LidarrActions(
              sources: sources,
              target: target,
              monitored: album.monitored,
              isStale: isStale,
            ),
            if (overview != null && overview.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(overview),
            ],
            if (facts.isNotEmpty) ...[
              SectionTitle(strings.details),
              FactList(facts),
            ],
            if (album.editions.length > 1)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  icon: const Icon(Icons.album_outlined),
                  label: Text(strings.changeEdition),
                  onPressed: locked
                      ? null
                      : () => unawaited(
                          changeAlbumEdition(screen, ref, sources, album),
                        ),
                ),
              ),
            if (album.links.isNotEmpty) ...[
              SectionTitle(strings.linksTitle),
              ExternalLinks(album.links),
            ],
          ],
        ),
        SliverToBoxAdapter(
          child: HistorySection(
            history: history.value,
            isLoading: history.isLoading,
            onRetry: () => ref.invalidate(historyProvider(key)),
            onShowAll: () =>
                unawaited(sources.navigator.openHistory(album.ref)),
          ),
        ),
        DetailBleed(
          child: MoreByArtist(sources: sources, album: album),
        ),
      ],
    );
  }

  List<(String, String)> _facts(
    BuildContext context,
    LidarrLocalizations strings,
  ) {
    final rating = album.ratings.firstOrNull;
    final edition = album.editions
        .where((edition) => edition.monitored)
        .firstOrNull;
    return [
      if (album.releaseDate case final date?)
        (
          strings.releaseDateFact,
          formatDay(context, DateTime(date.year, date.month, date.day)),
        ),
      if (album.disambiguation case final disambiguation?)
        (strings.disambiguationFact, disambiguation),
      if (album.secondaryTypes.isNotEmpty)
        (
          strings.secondaryTypesFact,
          album.secondaryTypes.join(strings.listSeparator),
        ),
      if (album.genres.isNotEmpty)
        (strings.genresFact, album.genres.join(strings.listSeparator)),
      if (rating != null)
        (
          strings.ratingFact,
          switch (rating.votes) {
            final votes? => strings.ratingValue(
              rating.value.toStringAsFixed(1),
              votes,
            ),
            null => strings.ratingValueOnly(rating.value.toStringAsFixed(1)),
          },
        ),
      if (album.duration case final duration?)
        (strings.totalLengthFact, trackLength(strings, duration)),
      if (album.sizeOnDisk > 0)
        (strings.sizeFact, formatBytes(context, album.sizeOnDisk)),
      if (edition != null)
        (
          strings.editionFact,
          [
            editionName(strings, edition),
            editionFacts(strings, edition),
          ].where((part) => part.isNotEmpty).join(strings.separator),
        ),
    ];
  }

  List<Widget> _tracks(
    BuildContext context,
    LidarrLocalizations strings, {
    required void Function(Track track, MediaFile file)? onChangeQuality,
    required void Function(Track track, MediaFile file)? onDelete,
  }) {
    Widget part(List<Widget> children) =>
        SliverList.list(children: [_ListHeading(strings.tracks), ...children]);

    switch (tracks) {
      case ViewLoading():
        return [
          part([LinearProgressIndicator(semanticsLabel: strings.tracks)]),
        ];
      case ViewError(:final failure):
        return [
          part([
            QuietReadFailure(
              heading: quietHeading(strings, failure, strings.tracksNotRead),
              failure: failure,
              retryLabel: strings.retryTracks,
              onRetry: onRetry,
            ),
          ]),
        ];
      case ViewData(:final value) when value.isEmpty:
        return [
          part([Text(strings.noTracks)]),
        ];
      case ViewData(:final value):
        final sorted = [...value]
          ..sort((a, b) => a.sortTitle.compareTo(b.sortTitle));
        final discs = <int, List<Track>>{};
        for (final track in sorted) {
          discs.putIfAbsent(track.discNumber, () => []).add(track);
        }
        return [
          SliverToBoxAdapter(child: _ListHeading(strings.tracks)),
          for (final MapEntry(key: disc, value: onDisc) in discs.entries) ...[
            if (discs.length > 1)
              SliverToBoxAdapter(child: _ListHeading(strings.disc(disc))),
            _rows(onDisc, onChangeQuality, onDelete),
          ],
        ];
    }
  }

  Widget _rows(
    List<Track> tracks,
    void Function(Track track, MediaFile file)? onChangeQuality,
    void Function(Track track, MediaFile file)? onDelete,
  ) => SliverList.builder(
    itemCount: tracks.length,
    itemBuilder: (context, index) => AlbumTrackRow(
      key: ValueKey(('track-row', tracks[index].ref)),
      track: tracks[index],
      onChangeQuality: onChangeQuality,
      onDelete: onDelete,
    ),
  );
}

class _ListHeading extends StatelessWidget {
  const _ListHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 4),
    child: SectionHeading(text),
  );
}
