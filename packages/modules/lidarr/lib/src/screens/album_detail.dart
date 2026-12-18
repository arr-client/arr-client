import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import '../lidarr_routes.dart';
import 'album_changes.dart';
import 'detail_parts.dart';
import 'labels.dart';
import 'lidarr_actions.dart';
import 'lidarr_actions_controller.dart';
import 'lidarr_controllers.dart';
import 'lidarr_sources.dart';
import 'track_file_card.dart';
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
      await Future.wait([
        ref.read(albumProvider(key).notifier).refresh(),
        ref.read(tracksProvider(key).notifier).refresh(),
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

    return DetailScroll(
      slivers: [
        SliverList.list(
          children: [
            const SizedBox(height: 16),
            if (artist != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.person_outline),
                title: Text(album.parentTitle ?? strings.openArtist),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    unawaited(context.push<void>(itemRoute(artist).location)),
              ),
            _Header(sources: sources, album: album),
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
            DetailSlot(
              DetailSlotName.downloadProgress,
              item: album.ref,
              parent: artist,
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
        SliverToBoxAdapter(
          child: HistorySection(
            history: history.value,
            isLoading: history.isLoading,
            onRetry: () => ref.invalidate(historyProvider(key)),
            onShowAll: () =>
                unawaited(sources.navigator.openHistory(album.ref)),
          ),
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
        SliverList.list(children: [SectionTitle(strings.tracks), ...children]);

    switch (tracks) {
      case ViewLoading():
        return [
          part([LinearProgressIndicator(semanticsLabel: strings.tracks)]),
        ];
      case ViewError(:final failure):
        return [
          part([
            Text(failureMessage(context, failure)),
            TextButton(onPressed: onRetry, child: Text(strings.retryTracks)),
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
          SliverToBoxAdapter(child: SectionTitle(strings.tracks)),
          for (final MapEntry(key: disc, value: onDisc) in discs.entries) ...[
            if (discs.length > 1)
              SliverToBoxAdapter(child: SectionTitle(strings.disc(disc))),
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
    itemBuilder: (context, index) => _TrackRow(
      track: tracks[index],
      onChangeQuality: onChangeQuality,
      onDelete: onDelete,
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.sources, required this.album});

  final LidarrSources sources;
  final Album album;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    final theme = Theme.of(context);
    final facts = [
      if (album.albumType case final type?) albumTypeName(strings, type),
      if (album.releaseDate case final date?)
        formatDay(context, DateTime(date.year, date.month, date.day)),
    ];
    final total = album.totalTrackCount > 0
        ? album.totalTrackCount
        : album.trackCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CoverBeside(
          cover: Artwork(
            images: album.images,
            types: const [MediaImageType.cover],
            loader: sources.artwork,
            width: coverWidth,
            aspectRatio: 1,
            placeholder: Icons.album_outlined,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(album.title, style: theme.textTheme.headlineSmall),
              ),
              if (facts.isNotEmpty) Text(facts.join(strings.separator)),
              const SizedBox(height: 8),
              ItemStateLine(album.state),
              if (album.sizeOnDisk > 0) ...[
                const SizedBox(height: 4),
                Text(
                  strings.sizeOnDisk(formatBytes(context, album.sizeOnDisk)),
                ),
              ],
            ],
          ),
        ),
        if (total > 0) ...[
          const SizedBox(height: 12),
          TracksOnDisk(files: album.trackFileCount, tracks: total),
        ],
      ],
    );
  }
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({
    required this.track,
    required this.onChangeQuality,
    required this.onDelete,
  });

  final Track track;

  final void Function(Track track, MediaFile file)? onChangeQuality;

  final void Function(Track track, MediaFile file)? onDelete;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    final file = track.file;
    final change = onChangeQuality;
    final delete = onDelete;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            numberedTrack(strings, track),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          if (track.duration case final duration?)
            Text(trackLength(strings, duration)),
          ItemStateLine(track.state),
          if (file != null)
            TrackFileCard(
              track: track,
              file: file,
              onChangeQuality: change == null
                  ? null
                  : () => change(track, file),
              onDelete: delete == null ? null : () => delete(track, file),
            ),
        ],
      ),
    );
  }
}
