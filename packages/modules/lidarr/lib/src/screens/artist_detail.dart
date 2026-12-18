import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import 'album_covers.dart';
import 'album_filter.dart';
import 'album_row.dart';
import 'albums_layout.dart';
import 'artist_steps.dart';
import 'detail_parts.dart';
import 'labels.dart';
import 'lidarr_actions.dart';
import 'lidarr_controllers.dart';
import 'lidarr_sources.dart';
import 'tracks_on_disk.dart';

class ArtistScreen extends ConsumerWidget {
  const ArtistScreen({
    required this.sources,
    required this.artistId,
    super.key,
  });

  final LidarrSources sources;

  final int artistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = sources.artist(artistId);
    final key = (sources, item);
    final state = ref.watch(artistProvider(key));
    final albums = ref.watch(albumsProvider(key));
    final shown = switch ((state, albums)) {
      (
        ViewData(:final value, staleness: final own),
        ViewData(staleness: final ofAlbums?),
      )
          when own == null || own.failure == null && ofAlbums.failure != null =>
        ViewData(value, staleness: ofAlbums),
      _ => state,
    };
    Future<void> refresh() async {
      ref
        ..invalidate(historyProvider(key))
        ..invalidate(optionsProvider(sources));
      await Future.wait([
        ref.read(artistProvider(key).notifier).refresh(),
        ref.read(albumsProvider(key).notifier).refresh(),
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
        body: StateScaffold<Artist>(
          state: shown,
          itemId: item,
          onRetry: () => unawaited(refresh()),
          builder: (context, artist, {required isStale}) => _ArtistBody(
            sources: sources,
            artist: artist,
            albums: albums,
            isStale: isStale,
            onRetry: () => unawaited(refresh()),
          ),
        ),
      ),
    );
  }
}

class _ArtistBody extends ConsumerWidget {
  const _ArtistBody({
    required this.sources,
    required this.artist,
    required this.albums,
    required this.isStale,
    required this.onRetry,
  });

  final LidarrSources sources;
  final Artist artist;
  final ViewState<List<Album>> albums;
  final bool isStale;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = LidarrLocalizations.of(context);
    final key = (sources, artist.ref);
    final options =
        ref.watch(optionsProvider(sources)).value ?? const <ServerOption>[];
    final history = ref.watch(historyProvider(key));
    final list = switch (albums) {
      ViewData(:final value) => value,
      ViewLoading() || ViewError() => const <Album>[],
    };
    final titles = {for (final album in list) album.ref: album.title};
    final overview = artist.overview;
    final facts = _facts(context, strings, options);

    return DetailScroll(
      slivers: [
        SliverList.list(
          children: [
            _Header(sources: sources, artist: artist),
            const SizedBox(height: 16),
            LidarrActions(
              sources: sources,
              target: MediaTarget(artist.ref),
              monitored: artist.monitored,
              isStale: isStale,
            ),
            ArtistSteps(sourcesKey: key),
            DetailSlot(DetailSlotName.downloadProgress, item: artist.ref),
            if (overview != null && overview.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(overview),
            ],
            SectionTitle(strings.details),
            if (facts.isNotEmpty) FactList(facts),
            NewItemsFact(
              name: strings.newAlbumsFact,
              value: artist.monitorNewItems,
              allWord: strings.monitorNewItemsAll,
              noneWord: strings.monitorNewItemsNone,
              newerWord: strings.monitorNewItemsNew,
              explanation: strings.newAlbumsNotMonitored,
              editLabel: strings.editArtist,
              onEdit: isStale
                  ? null
                  : () => unawaited(openArtistEdit(ref, sources, artist.ref)),
            ),
            if (artist.links.isNotEmpty) ...[
              SectionTitle(strings.linksTitle),
              ExternalLinks(artist.links),
            ],
          ],
        ),
        ..._albums(
          context,
          ref,
          strings,
          ref.watch(albumsLayoutProvider(sources)),
        ),
        SliverToBoxAdapter(
          child: HistorySection(
            history: history.value,
            isLoading: history.isLoading,
            onRetry: () => ref.invalidate(historyProvider(key)),
            onShowAll: () =>
                unawaited(sources.navigator.openHistory(artist.ref)),
            albumOf: (item) => titles[item],
          ),
        ),
      ],
    );
  }

  List<Widget> _albums(
    BuildContext context,
    WidgetRef ref,
    LidarrLocalizations strings,
    CoversLayout layout,
  ) {
    Widget part(List<Widget> children) =>
        SliverList.list(children: [SectionTitle(strings.albums), ...children]);

    switch (albums) {
      case ViewLoading():
        return [
          part([LinearProgressIndicator(semanticsLabel: strings.albums)]),
        ];
      case ViewError(:final failure):
        return [
          part([
            Text(failureMessage(context, failure)),
            TextButton(onPressed: onRetry, child: Text(strings.retryAlbums)),
          ]),
        ];
      case ViewData(:final value) when value.isEmpty:
        return [
          part([Text(strings.noAlbums)]),
        ];
      case ViewData(:final value):
        final filterKey = (sources, artist.ref);
        final filter = ref.watch(albumFilterProvider(filterKey));
        final now = DateTime.now();
        final counts = albumFilterCounts(value, now: now);
        final matching = [
          for (final album in value)
            if (albumMatches(filter, album, now: now)) album,
        ];
        final byType = <String, List<Album>>{};
        for (final album in matching) {
          byType.putIfAbsent(albumTypeOf(album), () => []).add(album);
        }
        void choose(AlbumFilter next) =>
            ref.read(albumFilterProvider(filterKey).notifier).choose(next);
        return [
          SliverToBoxAdapter(
            child: AlbumFilterBar(
              selected: filter,
              counts: counts,
              shown: matching.length,
              total: value.length,
              isStale: isStale,
              onChoose: choose,
            ),
          ),
          if (matching.isEmpty)
            SliverToBoxAdapter(
              child: AlbumFilterEmpty(
                filter: filter,
                isStale: isStale,
                onShowAll: () => choose(AlbumFilter.all),
              ),
            ),
          for (final (index, type)
              in (byType.keys.toList()..sort(compareAlbumTypes)).indexed) ...[
            SliverToBoxAdapter(
              child: index == 0
                  ? Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        SectionTitle(albumTypeLabel(strings, type)),
                        AlbumsLayoutToggle(sources: sources),
                      ],
                    )
                  : SectionTitle(albumTypeLabel(strings, type)),
            ),
            switch (layout) {
              CoversLayout.list => _rows(byType[type]!..sort(_newestFirst)),
              CoversLayout.covers => AlbumCoverGrid(
                sources: sources,
                albums: byType[type]!..sort(_newestFirst),
                artist: artist.ref,
                artistTitle: artist.title,
                isStale: isStale,
              ),
            },
          ],
        ];
    }
  }

  Widget _rows(List<Album> albums) => SliverList.builder(
    itemCount: albums.length,
    itemBuilder: (context, index) => AlbumRow(
      sources: sources,
      album: albums[index],
      artist: artist.ref,
      artistTitle: artist.title,
      isStale: isStale,
    ),
  );

  static int _newestFirst(Album a, Album b) {
    final byDate = switch ((a.releaseDate, b.releaseDate)) {
      (final first?, final second?) => second.compareTo(first),
      (null, null) => 0,
      (null, _) => -1,
      (_, null) => 1,
    };
    return byDate != 0 ? byDate : a.sortTitle.compareTo(b.sortTitle);
  }

  List<(String, String)> _facts(
    BuildContext context,
    LidarrLocalizations strings,
    List<ServerOption> options,
  ) {
    String? option(ServerOptionKind kind, int? id) => options
        .where((option) => option.kind == kind && option.id == id)
        .firstOrNull
        ?.label;
    final quality = option(
      ServerOptionKind.qualityProfile,
      artist.qualityProfileId,
    );
    final metadata = option(
      ServerOptionKind.metadataProfile,
      artist.metadataProfileId,
    );
    final tags = [
      for (final id in artist.tagIds) ?option(ServerOptionKind.tag, id),
    ]..sort();

    final genres = artist.genres.join(strings.listSeparator);
    final rating = artist.ratings.firstOrNull;
    final status = switch (artist.status) {
      SeriesStatus.continuing => strings.artistStatusContinuing,
      SeriesStatus.ended => strings.artistStatusEnded,
      _ => null,
    };
    String? album(String? title, DateTime? date) {
      final day = date == null
          ? null
          : formatDay(context, DateTime(date.year, date.month, date.day));
      return switch ((title, day)) {
        (final title?, final day?) => strings.albumWithDate(title, day),
        (final title?, null) => title,
        (null, final day?) => day,
        _ => null,
      };
    }

    final next = album(artist.nextAlbumTitle, artist.nextAlbum);
    final last = album(artist.lastAlbumTitle, artist.lastAlbum);

    return [
      if (artist.artistType case final type?) (strings.artistTypeFact, type),
      if (status != null) (strings.artistStatusFact, status),
      if (genres.isNotEmpty) (strings.genresFact, genres),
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
      if (next != null) (strings.nextAlbumFact, next),
      if (last != null) (strings.lastAlbumFact, last),
      if (quality != null) (strings.qualityProfile, quality),
      if (metadata != null) (strings.metadataProfile, metadata),
      if (tags.isNotEmpty) (strings.tags, tags.join(strings.listSeparator)),
      if (artist.path case final path?) (strings.path, path),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.sources, required this.artist});

  final LidarrSources sources;
  final Artist artist;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    final theme = Theme.of(context);
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(artist.title, style: theme.textTheme.headlineSmall),
        ),
        const SizedBox(height: 8),
        ItemStateLine(artist.state),
        if (artist.sizeOnDisk > 0) ...[
          const SizedBox(height: 4),
          Text(strings.sizeOnDisk(formatBytes(context, artist.sizeOnDisk))),
        ],
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            Center(
              child: Artwork(
                images: artist.images,
                types: const [MediaImageType.fanart, MediaImageType.banner],
                loader: sources.artwork,
                width: width < 480 ? width : 480,
                aspectRatio: 16 / 9,
              ),
            ),
            const SizedBox(height: 16),
            CoverBeside(
              cover: Artwork(
                images: artist.images,
                types: const [MediaImageType.poster, MediaImageType.cover],
                loader: sources.artwork,
                width: coverWidth,
                aspectRatio: 1,
                placeholder: Icons.person_outline,
              ),
              child: title,
            ),
            if (artist.trackCount > 0) ...[
              const SizedBox(height: 12),
              TracksOnDisk(
                files: artist.trackFileCount,
                tracks: artist.trackCount,
              ),
            ],
          ],
        );
      },
    );
  }
}
