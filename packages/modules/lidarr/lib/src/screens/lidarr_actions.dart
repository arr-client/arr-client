library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/files.dart';
import '../l10n/generated/lidarr_localizations.dart';
import 'files_preview_page.dart';
import 'labels.dart';
import 'lidarr_actions_controller.dart';
import 'lidarr_controllers.dart';
import 'lidarr_sources.dart';

class LidarrActionsScope extends ConsumerWidget {
  const LidarrActionsScope({
    required this.sources,
    required this.target,
    required this.child,
    super.key,
  });

  final LidarrSources sources;

  final MediaTarget target;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = lidarrActionsProvider((sources, target));
    ref.listen(provider, (_, _) {});
    return RouteCurrentListener(
      onChanged: (current) => ref.read(provider.notifier).shown = current,
      child: child,
    );
  }
}

class LidarrActions extends ConsumerWidget {
  const LidarrActions({
    required this.sources,
    required this.target,
    required this.monitored,
    required this.isStale,
    this.searchInHeader = false,
    this.showControls = true,
    this.showProgress = true,
    super.key,
  });

  final LidarrSources sources;

  final MediaTarget target;

  final bool monitored;

  final bool isStale;

  final bool searchInHeader;

  final bool showControls;

  final bool showProgress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = LidarrLocalizations.of(context);
    final key = (sources, target);
    final state = ref.watch(lidarrActionsProvider(key));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showControls) ...[
          MonitorSwitch(
            value: state.monitored ?? monitored,
            saving: state.savingMonitored,
            onChanged: isStale
                ? null
                : (value) => unawaited(_setMonitored(context, ref, value)),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!searchInHeader &&
                  sources.commands.supports(CommandAction.search, target))
                FilledButton.icon(
                  icon: const Icon(Icons.search),
                  label: Text(strings.automaticSearch),
                  onPressed:
                      isStale ||
                          (state.commands[CommandAction.search]?.busy ?? false)
                      ? null
                      : () => unawaited(
                          startCommand(context, ref, key, CommandAction.search),
                        ),
                ),
              OutlinedButton.icon(
                icon: const Icon(Icons.manage_search),
                label: Text(strings.interactiveSearch),
                onPressed: isStale
                    ? null
                    : () => unawaited(
                        _openFlow(
                          ref,
                          key,
                          () => sources.navigator.openReleases(target),
                        ),
                      ),
              ),
            ],
          ),
        ],
        if (showProgress)
          for (final action in CommandAction.values)
            if (state.commands[action] case final progress?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: CommandProgressView(action: action, progress: progress),
              ),
      ],
    );
  }

  Future<void> _setMonitored(
    BuildContext context,
    WidgetRef ref,
    bool monitored,
  ) {
    final strings = LidarrLocalizations.of(context);
    final controller = ref.read(
      lidarrActionsProvider((sources, target)).notifier,
    );
    final (on, off) = target.item.kind == MediaKind.album
        ? (strings.albumMonitorOnAccepted, strings.albumMonitorOffAccepted)
        : (strings.artistMonitorOnAccepted, strings.artistMonitorOffAccepted);
    return runAction<void>(
      context,
      action: () => controller.setMonitored(monitored),
      acceptedMessage: monitored ? on : off,
      onRefresh: () => unawaited(controller.reload()),
      onGone: () => unawaited(controller.reload()),
    );
  }
}

class AlbumUpgradeLine extends ConsumerWidget {
  const AlbumUpgradeLine({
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
    final read = switch (tracks) {
      ViewData(:final value) => value,
      ViewLoading() || ViewError() => null,
    };
    if (read == null) return const SizedBox.shrink();
    final files = [for (final track in read) ?track.file];
    final below = files.belowCutoff;
    if (below == 0) return const SizedBox.shrink();
    final target = MediaTarget(album.ref);
    final key = (sources, target);
    final busy = ref.watch(
      lidarrActionsProvider(
        key,
      ).select((state) => state.commands[CommandAction.search]?.busy ?? false),
    );
    final canSearch = sources.commands.supports(CommandAction.search, target);
    return UpgradeLine(
      below: below,
      total: files.length,
      title: [?album.parentTitle, album.title].join(' - '),
      onSearch: !canSearch || isStale || busy
          ? null
          : () => unawaited(
              startCommand(context, ref, key, CommandAction.search),
            ),
    );
  }
}

Future<void> searchAlbum(
  BuildContext context,
  WidgetRef ref,
  LidarrSources sources,
  ItemRef album,
) => startCommand(context, ref, (
  sources,
  MediaTarget(album),
), CommandAction.search);

Future<void> startCommand(
  BuildContext context,
  WidgetRef ref,
  TargetKey key,
  CommandAction action,
) {
  final controller = ref.read(lidarrActionsProvider(key).notifier);
  return runAction<Command>(
    context,
    action: () => controller.start(action),
    acceptedMessage: commandAcceptedMessage(
      UiLocalizations.of(context),
      action,
    ),
    onRefresh: () => unawaited(controller.reload()),
    onGone: () => unawaited(controller.reload()),
  );
}

Future<void> _openFlow(
  WidgetRef ref,
  TargetKey key,
  Future<void> Function() open,
) async {
  final controller = ref.read(lidarrActionsProvider(key).notifier);
  await open();
  await controller.reload();
}

Future<void> openArtistEdit(
  WidgetRef ref,
  LidarrSources sources,
  ItemRef item,
) => _openFlow(ref, (
  sources,
  MediaTarget(item),
), () => sources.navigator.openEdit(item));

ItemRef? _artistOf(WidgetRef ref, LidarrSources sources, ItemRef item) {
  if (item.kind == MediaKind.artist) return item;
  return switch (ref.read(albumProvider((sources, item)))) {
    ViewData(:final value) => value.parent,
    _ => null,
  };
}

Future<void> _openFiles(
  BuildContext context,
  WidgetRef ref,
  LidarrSources sources,
  ItemRef item,
  FileJob job,
) async {
  final artist = _artistOf(ref, sources, item);
  if (artist == null) return;
  await openFilesPreview(
    context,
    sources: sources,
    job: job,
    artist: artist,
    album: item.kind == MediaKind.album ? item : null,
  );
}

Future<void> _openDeleteFlow(
  BuildContext context,
  WidgetRef ref,
  TargetKey key,
  Future<bool> Function() open,
) async {
  final deleted = await open();
  if (deleted && context.mounted && await Navigator.maybePop(context)) return;
  await ref.read(lidarrActionsProvider(key).notifier).reload();
}

Future<void> deleteTrackFile(
  BuildContext context,
  WidgetRef ref,
  LidarrSources sources,
  Track track,
  MediaFile file,
) async {
  final strings = LidarrLocalizations.of(context);
  final album = track.parent;
  if (album == null) return;
  final confirmed = await showConfirmDialog(
    context,
    title: strings.deleteFileTitle,
    target: file.path,
    consequence: strings.deleteFileConsequence(trackTitle(strings, track)),
    confirmLabel: strings.deleteFile,
  );
  if (!confirmed || !context.mounted) return;

  final stillListed = switch (ref.read(tracksProvider((sources, album)))) {
    ViewData(:final value, staleness: null) => value.any(
      (now) =>
          now.ref == track.ref &&
          now.file?.id == file.id &&
          now.file?.path == file.path,
    ),
    _ => false,
  };
  if (!stillListed) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(strings.fileChanged)));
    return;
  }
  final controller = ref.read(
    lidarrActionsProvider((sources, MediaTarget(album))).notifier,
  );
  await runAction<void>(
    context,
    action: () => controller.deleteFile(file),
    acceptedMessage: strings.fileDeleted,
    onRefresh: () {},
    onGone: () {},
  );
}

enum _MenuEntry { edit, refresh, rescan, previewRename, previewRetag, delete }

class LidarrMenu extends ConsumerWidget {
  const LidarrMenu({
    required this.sources,
    required this.item,
    required this.isStale,
    super.key,
  });

  final LidarrSources sources;

  final ItemRef item;

  final bool isStale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = LidarrLocalizations.of(context);
    final target = MediaTarget(item);
    final key = (sources, target);
    final commands = ref.watch(
      lidarrActionsProvider(key).select((state) => state.commands),
    );
    final navigator = sources.navigator;
    final isAlbum = item.kind == MediaKind.album;

    PopupMenuItem<_MenuEntry> entry(
      _MenuEntry value,
      String label, {
      CommandAction? command,
    }) => PopupMenuItem(
      value: value,
      enabled: !(commands[command]?.busy ?? false),
      child: Text(label),
    );

    return PopupMenuButton<_MenuEntry>(
      tooltip: strings.moreActions,
      enabled: !isStale,
      onSelected: (chosen) => unawaited(switch (chosen) {
        _MenuEntry.edit => _openFlow(ref, key, () => navigator.openEdit(item)),
        _MenuEntry.refresh => startCommand(
          context,
          ref,
          key,
          CommandAction.refresh,
        ),
        _MenuEntry.rescan => startCommand(
          context,
          ref,
          key,
          CommandAction.rescan,
        ),
        _MenuEntry.previewRename => _openFiles(
          context,
          ref,
          sources,
          item,
          FileJob.rename,
        ),
        _MenuEntry.previewRetag => _openFiles(
          context,
          ref,
          sources,
          item,
          FileJob.retag,
        ),
        _MenuEntry.delete => _openDeleteFlow(
          context,
          ref,
          key,
          () => navigator.openDelete(item),
        ),
      }),
      itemBuilder: (context) => [
        if (!isAlbum) entry(_MenuEntry.edit, strings.editArtist),
        if (sources.commands.supports(CommandAction.refresh, target))
          entry(
            _MenuEntry.refresh,
            strings.refreshMetadata,
            command: CommandAction.refresh,
          ),
        if (sources.commands.supports(CommandAction.rescan, target))
          entry(
            _MenuEntry.rescan,
            strings.rescanFiles,
            command: CommandAction.rescan,
          ),
        if (_artistOf(ref, sources, item) != null) ...[
          entry(_MenuEntry.previewRename, strings.previewRename),
          entry(_MenuEntry.previewRetag, strings.previewRetag),
        ],
        entry(
          _MenuEntry.delete,
          isAlbum ? strings.deleteAlbum : strings.deleteArtist,
        ),
      ],
    );
  }
}
