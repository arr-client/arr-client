library;

import 'dart:async';
import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import '../lidarr_routes.dart';
import 'album_row.dart';
import 'album_row_controller.dart';
import 'labels.dart';
import 'lidarr_sources.dart';
import 'tracks_on_disk.dart';

const albumCoverMinWidth = 130.0;

const albumCoverGap = 12.0;

const albumCoverBarHeight = 6.0;

const _menuSize = 48.0;

const _captionPad = 8.0;

const _captionGap = 4.0;

int albumCoverColumns(double width, double textScale) {
  final least = albumCoverMinWidth * math.max(1.0, textScale);
  return math.max(
    1,
    ((width + albumCoverGap) / (least + albumCoverGap)).floor(),
  );
}

String albumCoverYear(BuildContext context, Album album) {
  final released = album.releaseDate;
  if (released == null) return '';
  return NumberFormat(
    '0',
    Localizations.localeOf(context).toString(),
  ).format(released.year);
}

String albumCoverDetail(
  BuildContext context,
  LidarrLocalizations strings,
  Album album,
) => [
  albumCoverYear(context, album),
  ...album.secondaryTypes,
].where((part) => part.isNotEmpty).join(strings.listSeparator);

class _Caption {
  const _Caption({
    required this.title,
    required this.detail,
    required this.chip,
    required this.icon,
  });

  final TextStyle title;
  final TextStyle detail;
  final TextStyle chip;
  final double icon;
}

double _textHeight(
  String text,
  TextStyle style,
  TextScaler scaler,
  TextDirection direction,
  double width,
) {
  if (text.isEmpty) return 0;
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: direction,
    textScaler: scaler,
  )..layout(maxWidth: math.max(1, width));
  final height = painter.height;
  painter.dispose();
  return height;
}

double albumCaptionHeight(
  BuildContext context,
  List<Album> albums,
  double tileWidth,
) {
  final strings = LidarrLocalizations.of(context);
  final ui = UiLocalizations.of(context);
  final theme = Theme.of(context).textTheme;
  final scaler = MediaQuery.textScalerOf(context);
  final direction = Directionality.of(context);
  final caption = _Caption(
    title: theme.bodyMedium!,
    detail: theme.bodySmall!,
    chip: DefaultTextStyle.of(context).style.merge(theme.bodyMedium),
    icon: scaler.scale(16),
  );
  var title = 0.0;
  var detail = 0.0;
  for (final album in albums) {
    title = math.max(
      title,
      _textHeight(album.title, caption.title, scaler, direction, tileWidth),
    );
    detail = math.max(
      detail,
      _textHeight(
        albumCoverDetail(context, strings, album),
        caption.detail,
        scaler,
        direction,
        tileWidth,
      ),
    );
  }
  var chip = 0.0;
  for (final state in {for (final album in albums) album.state}) {
    chip = math.max(
      chip,
      math.max(
            caption.icon,
            _textHeight(
              state.stateLabel(ui),
              caption.chip,
              scaler,
              direction,
              tileWidth - 12 - caption.icon - 4,
            ),
          ) +
          4,
    );
  }
  return _captionPad +
      title +
      (detail > 0 ? _captionGap + detail : 0) +
      _captionGap +
      chip;
}

class AlbumCoverGrid extends StatefulWidget {
  const AlbumCoverGrid({
    required this.sources,
    required this.albums,
    required this.artist,
    required this.artistTitle,
    required this.isStale,
    super.key,
  });

  final LidarrSources sources;

  final List<Album> albums;

  final ItemRef artist;

  final String artistTitle;

  final bool isStale;

  @override
  State<AlbumCoverGrid> createState() => _AlbumCoverGridState();
}

class _AlbumCoverGridState extends State<AlbumCoverGrid> {
  Object? _basis;
  double _caption = 0;

  double _captionFor(BuildContext context, double tileWidth) {
    final strings = LidarrLocalizations.of(context);
    final basis = Object.hash(
      tileWidth,
      MediaQuery.textScalerOf(context),
      Theme.of(context).textTheme,
      Localizations.localeOf(context),
      Object.hashAll([
        for (final album in widget.albums)
          Object.hash(
            album.title,
            album.state,
            albumCoverDetail(context, strings, album),
          ),
      ]),
    );
    if (basis != _basis) {
      _basis = basis;
      _caption = albumCaptionHeight(context, widget.albums, tileWidth);
    }
    return _caption;
  }

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.crossAxisExtent;
      final columns = albumCoverColumns(
        width,
        MediaQuery.textScalerOf(context).scale(1),
      );
      final tileWidth = (width - albumCoverGap * (columns - 1)) / columns;
      final caption = _captionFor(context, tileWidth);
      return SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: albumCoverGap,
          crossAxisSpacing: albumCoverGap,
          mainAxisExtent: tileWidth + caption,
        ),
        itemCount: widget.albums.length,
        itemBuilder: (context, index) => AlbumCoverTile(
          sources: widget.sources,
          album: widget.albums[index],
          artist: widget.artist,
          artistTitle: widget.artistTitle,
          isStale: widget.isStale,
          width: tileWidth,
        ),
      );
    },
  );
}

enum _CoverAction { monitor, search }

class AlbumCoverTile extends ConsumerWidget {
  const AlbumCoverTile({
    required this.sources,
    required this.album,
    required this.artist,
    required this.artistTitle,
    required this.isStale,
    required this.width,
    super.key,
  });

  final LidarrSources sources;

  final Album album;

  final ItemRef artist;

  final String artistTitle;

  final bool isStale;

  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = LidarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(albumRowProvider((sources, album.ref, artist)));
    final monitored = state.monitored ?? album.monitored;
    final tracks = albumTracksText(strings, album);
    final detail = albumCoverDetail(context, strings, album);
    final type = albumTypeName(strings, albumTypeOf(album));
    final year = albumCoverYear(context, album);
    final canSearch = sources.commands.supports(
      CommandAction.search,
      MediaTarget(album.ref),
    );
    void open() => unawaited(context.push<void>(itemRoute(album.ref).location));
    final label = [
      album.title,
      type,
      if (year.isNotEmpty) year,
      album.state.stateLabel(ui),
      ?tracks,
    ].join(strings.listSeparator);
    return StateAccent(
      state: album.state,
      child: Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              button: true,
              label: label,
              onTap: open,
              excludeSemantics: true,
              child: InkWell(
                key: ValueKey('album-cover-${album.ref.remoteId}'),
                borderRadius: BorderRadius.circular(8),
                onTap: open,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox.square(
                      dimension: width,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: ArtworkPoster(
                              kind: MediaKind.album,
                              images: album.images,
                              artwork: sources.artwork,
                              width: width,
                              title: album.title,
                            ),
                          ),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: TracksBar(
                              files: album.trackFileCount,
                              tracks: album.trackCount,
                              height: albumCoverBarHeight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: _captionPad),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(album.title, style: theme.textTheme.bodyMedium),
                          if (detail.isNotEmpty) ...[
                            const SizedBox(height: _captionGap),
                            Text(
                              detail,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: _captionGap),
                          ItemStateLine(album.state),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          PositionedDirectional(
            top: 0,
            end: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface.withValues(alpha: 0.85),
                shape: BoxShape.circle,
              ),
              child: PopupMenuButton<_CoverAction>(
                key: ValueKey('album-menu-${album.ref.remoteId}'),
                tooltip: strings.albumCoverMenu(album.title),
                padding: const EdgeInsets.all((_menuSize - 24) / 2),
                enabled: !isStale,
                onSelected: (action) => unawaited(switch (action) {
                  _CoverAction.monitor => setAlbumMonitored(
                    context,
                    ref,
                    sources,
                    album,
                    artist,
                    monitored: !monitored,
                  ),
                  _CoverAction.search => searchAlbum(
                    context,
                    ref,
                    sources,
                    album,
                    artist,
                    artistTitle,
                  ),
                }),
                itemBuilder: (context) => [
                  CheckedPopupMenuItem(
                    value: _CoverAction.monitor,
                    checked: monitored,
                    enabled: !state.saving,
                    child: Text(strings.albumMonitorSwitch(album.title)),
                  ),
                  if (canSearch)
                    PopupMenuItem(
                      value: _CoverAction.search,
                      enabled: !state.searching,
                      child: Text(strings.albumSearchTooltip(album.title)),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
