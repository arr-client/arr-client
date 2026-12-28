library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_tiles.dart';
import '../calendar/today.dart';
import 'music_discover_data.dart';
import 'music_discover_parts.dart';

DateTime releaseDay(DateTime release) =>
    DateTime(release.year, release.month, release.day);

class MusicMoreRail extends ConsumerStatefulWidget {
  const MusicMoreRail({
    required this.instanceId,
    this.lately = false,
    super.key,
  });

  final String instanceId;

  final bool lately;

  @override
  ConsumerState<MusicMoreRail> createState() => _MusicMoreRailState();
}

class _MusicMoreRailState extends ConsumerState<MusicMoreRail> {
  final _busy = <int>{};

  Future<void> _monitor(Album album) async {
    final strings = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final library = ref
        .read(scopeProvider)
        ?.instance(widget.instanceId)
        ?.capability(CapabilityKind.library);
    if (library == null) return;
    final id = album.ref.remoteId;
    setState(() => _busy.add(id));
    Result<void, ServiceFailure> result;
    try {
      result = await library.setMonitored(MediaTarget(album.ref), true);
    } on Object {
      result = const Err(MalformedResponse());
    }
    if (!mounted) return;
    setState(() => _busy.remove(id));
    switch (result) {
      case Ok():
        ref.invalidate(unmonitoredAlbumsProvider(widget.instanceId));
        messenger.showSnackBar(
          SnackBar(content: Text(strings.musicMonitoring(album.title))),
        );
      case Err(:final error):
        if (error is OutcomeUnknown) {
          ref.invalidate(unmonitoredAlbumsProvider(widget.instanceId));
        }
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              strings.musicMonitorFailed(
                album.title,
                failureMessage(context, error),
              ),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final id = widget.instanceId;
    final albums = ref.watch(unmonitoredAlbumsProvider(id));
    final library = ref.watch(musicLibraryProvider(id));
    void retry() => ref.invalidate(unmonitoredAlbumsProvider(id));
    final lately = widget.lately;
    final heading = MusicHeading(
      title: lately ? strings.musicLatelyHeading : strings.musicMoreHeading,
      note: lately ? strings.musicLatelyNote : strings.musicMoreNote,
    );
    Widget framed(Widget child) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [heading, child],
    );
    final read = albums.value;
    if (lately && (read == null || read is Err)) {
      return const SizedBox.shrink();
    }
    if (read == null) {
      if (albums.hasError) {
        return framed(
          MusicNotice(
            message: strings.musicMoreFailed,
            failure: const MalformedResponse(),
            retryLabel: strings.musicRetryMore,
            onRetry: retry,
          ),
        );
      }
      return framed(MusicSkeleton(label: strings.musicLoadingMore));
    }
    switch (read) {
      case Err(:final error):
        return framed(
          MusicNotice(
            message: strings.musicMoreFailed,
            failure: error,
            retryLabel: strings.musicRetryMore,
            onRetry: retry,
          ),
        );
      case Ok(:final value):
        final artists = library.value;
        if (artists == null) {
          return library.hasError || lately
              ? const SizedBox.shrink()
              : framed(MusicSkeleton(label: strings.musicLoadingMore));
        }
        if (artists is! Ok<MusicLibrary, ServiceFailure>) {
          return const SizedBox.shrink();
        }
        final more = lately
            ? releasedLately(
                value,
                artists.value.artists,
                calendarDate(ref.watch(todayProvider)),
              )
            : moreFromFollowed(
                value,
                artists.value.artists,
                except: releasedLately(
                  value,
                  artists.value.artists,
                  calendarDate(ref.watch(todayProvider)),
                ).shown,
              );
        if (more.shown.isEmpty) return const SizedBox.shrink();
        final stale = artists.value.staleSince;
        final capped = more.total > more.shown.length;
        final width = PosterCard.widthFor(MediaQuery.sizeOf(context).width);
        const button = PosterCard.gap + musicTarget;
        final height =
            PosterCard.heightFor(
              context,
              width: width,
              reason: true,
              square: true,
            ) +
            button;
        final artwork = ref.watch(scopeProvider)?.instance(id)?.context.artwork;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading,
            if (stale != null)
              MusicNotice(
                message: strings.musicMoreOld,
                staleSince: stale,
                retryLabel: strings.musicRetryGenres,
                onRetry: () => ref.invalidate(musicLibraryProvider(id)),
              ),
            if (capped)
              Padding(
                padding: musicMargin(context)
                    .add(const EdgeInsets.only(top: 4)),
                child: Text(
                  lately
                      ? strings.musicLatelyCapped(more.shown.length, more.total)
                      : strings.musicMoreCapped(more.shown.length, more.total),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 8),
            SizedBox(
              height: height,
              child: FocusTraversalGroup(
                policy: ReadingOrderTraversalPolicy(),
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemExtent: width + PosterCard.gap,
                  padding: const EdgeInsetsDirectional.only(
                    start: PosterRail.margin,
                  ),
                  itemCount: more.shown.length,
                  itemBuilder: (context, index) {
                    final album = more.shown[index];
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: PosterCard.gap,
                      ),
                      child: _MoreItem(
                        album: album,
                        width: width,
                        artwork: artwork,
                        index: index,
                        count: more.shown.length,
                        busy:
                            stale != null || _busy.contains(album.ref.remoteId),
                        onOpen: () =>
                            openItem(context, ref, album.ref, album.title),
                        onMonitor: () => unawaited(_monitor(album)),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        );
    }
  }
}

class _MoreItem extends StatelessWidget {
  const _MoreItem({
    required this.album,
    required this.width,
    required this.artwork,
    required this.index,
    required this.count,
    required this.busy,
    required this.onOpen,
    required this.onMonitor,
  });

  final Album album;
  final double width;
  final ArtworkLoader? artwork;
  final int index;
  final int count;
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback onMonitor;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final released = album.releaseDate;
    final artist = album.parentTitle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PosterCard(
          kind: MediaKind.album,
          images: album.images,
          artwork: artwork,
          title: artist == null ? album.title : '$artist - ${album.title}',
          width: width,
          square: true,
          reason: released == null
              ? null
              : formatShortDay(context, releaseDay(released.toUtc())),
          chip: PosterChip(
            icon: Icons.bookmark_border,
            label: strings.musicNotMonitored,
          ),
          index: index,
          count: count,
          onTap: onOpen,
        ),
        const SizedBox(height: PosterCard.gap),
        SizedBox(
          width: width,
          height: musicTarget,
          child: Semantics(
            button: true,
            enabled: !busy,
            label: strings.musicMonitorAlbum(album.title),
            excludeSemantics: true,
            onTap: busy ? null : onMonitor,
            child: FilledButton.tonal(
              onPressed: busy ? null : onMonitor,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, musicTarget),
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(strings.musicMonitor, maxLines: 1),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
