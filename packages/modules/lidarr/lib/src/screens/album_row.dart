library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import '../lidarr_routes.dart';
import 'album_row_controller.dart';
import 'detail_parts.dart';
import 'lidarr_sources.dart';

const _target = 48.0;

String? albumTracksText(LidarrLocalizations strings, Album album) {
  if (album.trackCount > 0) {
    return strings.albumTracksOf(album.trackFileCount, album.trackCount);
  }
  if (album.totalTrackCount > 0) {
    return strings.albumTracksUnwanted(album.totalTrackCount);
  }
  return null;
}

class AlbumRow extends ConsumerWidget {
  const AlbumRow({
    required this.sources,
    required this.album,
    required this.artist,
    required this.artistTitle,
    required this.isStale,
    super.key,
  });

  final LidarrSources sources;

  final Album album;

  final ItemRef artist;

  final String artistTitle;

  final bool isStale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = LidarrLocalizations.of(context);
    final key = (sources, album.ref, artist);
    final state = ref.watch(albumRowProvider(key));
    final monitored = state.monitored ?? album.monitored;
    final released = album.releaseDate;
    final tracks = albumTracksText(strings, album);
    final secondary = album.secondaryTypes.join(strings.listSeparator);
    final canSearch = sources.commands.supports(
      CommandAction.search,
      MediaTarget(album.ref),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Artwork(
            images: album.images,
            types: const [MediaImageType.cover],
            loader: sources.artwork,
            width: 48,
            aspectRatio: 1,
            placeholder: Icons.album_outlined,
          ),
          title: Text(album.title),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (secondary.isNotEmpty) Text(secondary),
              if (released != null)
                Text(
                  strings.albumReleaseDate(
                    formatDay(
                      context,
                      DateTime(released.year, released.month, released.day),
                    ),
                  ),
                ),
              ?switch (tracks) {
                final text? => Text(text),
                null => null,
              },
              ItemStateLine(album.state),
            ],
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () =>
              unawaited(context.push<void>(itemRoute(album.ref).location)),
        ),
        Row(
          children: [
            Expanded(
              child: _MonitorToggle(
                key: ValueKey('album-monitor-${album.ref.remoteId}'),
                label: strings.albumMonitorSwitch(album.title),
                value: monitored,
                saving: state.saving,
                onChanged: isStale
                    ? null
                    : (value) => unawaited(_setMonitored(context, ref, value)),
              ),
            ),
            if (canSearch)
              IconButton(
                key: ValueKey('album-search-${album.ref.remoteId}'),
                constraints: const BoxConstraints(
                  minWidth: _target,
                  minHeight: _target,
                ),
                tooltip: strings.albumSearchTooltip(album.title),
                icon: const Icon(Icons.search),
                onPressed: isStale || state.searching
                    ? null
                    : () => unawaited(_search(context, ref)),
              ),
          ],
        ),
        const Divider(height: 1),
      ],
    );
  }

  Future<void> _setMonitored(
    BuildContext context,
    WidgetRef ref,
    bool monitored,
  ) {
    final strings = LidarrLocalizations.of(context);
    final provider = albumRowProvider((sources, album.ref, artist));
    if (ref.read(provider).saving) return Future.value();
    final controller = ref.read(provider.notifier);
    return runAction<void>(
      context,
      action: () => controller.setMonitored(monitored),
      acceptedMessage: monitored
          ? strings.albumMonitorOnAccepted
          : strings.albumMonitorOffAccepted,
      onRefresh: () {},
      onGone: () {},
    );
  }

  Future<void> _search(BuildContext context, WidgetRef ref) async {
    final strings = LidarrLocalizations.of(context);
    final controller = ref.read(
      albumRowProvider((sources, album.ref, artist)).notifier,
    );
    if (!controller.beginSearch()) return;
    final confirmed = await showConfirmDialog(
      context,
      title: strings.searchAlbumTitle(album.title),
      target: strings.searchAlbumTarget(artistTitle, album.title),
      consequence: strings.searchAlbumConsequence,
      confirmLabel: strings.searchAlbumConfirm,
      destructive: false,
    );
    if (!confirmed || !context.mounted) {
      controller.endSearch();
      return;
    }
    await runAction<Command>(
      context,
      action: controller.search,
      acceptedMessage: commandAcceptedMessage(
        UiLocalizations.of(context),
        CommandAction.search,
      ),
      onRefresh: () {},
      onGone: () {},
    );
  }
}

class _MonitorToggle extends StatelessWidget {
  const _MonitorToggle({
    required this.label,
    required this.value,
    required this.saving,
    required this.onChanged,
    super.key,
  });

  final String label;

  final bool value;

  final bool saving;

  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = UiLocalizations.of(context);
    final callback = saving ? null : onChanged;
    return Semantics(
      toggled: value,
      enabled: callback != null,
      label: label,
      onTap: callback == null ? null : () => callback(!value),
      excludeSemantics: true,
      child: InkWell(
        onTap: callback == null ? null : () => callback(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _target),
          child: Row(
            children: [
              Expanded(child: Text(strings.monitored)),
              const SizedBox(width: 8),
              Switch(value: value, onChanged: callback),
            ],
          ),
        ),
      ),
    );
  }
}
