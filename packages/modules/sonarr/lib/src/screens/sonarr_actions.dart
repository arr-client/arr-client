library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import '../sonarr_routes.dart';
import 'colour_key_sheet.dart';
import 'labels.dart';
import 'rename_page.dart';
import 'sonarr_actions_controller.dart';
import 'sonarr_controllers.dart';
import 'sonarr_sources.dart';

class SonarrActionsScope extends ConsumerWidget {
  const SonarrActionsScope({
    required this.sources,
    required this.target,
    required this.child,
    super.key,
  });

  final SonarrSources sources;

  final MediaTarget target;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = sonarrActionsProvider((sources, target));
    ref.listen(provider, (_, _) {});
    return RouteCurrentListener(
      onChanged: (current) => ref.read(provider.notifier).shown = current,
      child: child,
    );
  }
}

class SonarrActions extends ConsumerWidget {
  const SonarrActions({
    required this.sources,
    required this.target,
    required this.monitored,
    required this.isStale,
    this.searchInHeader = false,
    super.key,
  });

  final SonarrSources sources;

  final MediaTarget target;

  final bool? monitored;

  final bool isStale;

  final bool searchInHeader;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SonarrLocalizations.of(context);
    final key = (sources, target);
    final state = ref.watch(sonarrActionsProvider(key));
    final hasReleases =
        target.item.kind == MediaKind.episode || target.seasonNumber != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (monitored case final monitored?)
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
            if (hasReleases)
              OutlinedButton.icon(
                icon: const Icon(Icons.manage_search),
                label: Text(strings.interactiveSearch),
                onPressed: isStale
                    ? null
                    : () => unawaited(
                        openFlow(
                          ref,
                          key,
                          () => sources.navigator.openReleases(target),
                        ),
                      ),
              ),
          ],
        ),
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
    final strings = SonarrLocalizations.of(context);
    final controller = ref.read(
      sonarrActionsProvider((sources, target)).notifier,
    );
    final (on, off) = switch ((target.item.kind, target.seasonNumber)) {
      (MediaKind.episode, _) => (
        strings.episodeMonitorOnAccepted,
        strings.episodeMonitorOffAccepted,
      ),
      (_, null) => (
        strings.seriesMonitorOnAccepted,
        strings.seriesMonitorOffAccepted,
      ),
      _ => (strings.seasonMonitorOnAccepted, strings.seasonMonitorOffAccepted),
    };
    return runAction<void>(
      context,
      action: () => controller.setMonitored(monitored),
      acceptedMessage: monitored ? on : off,
      onRefresh: () => unawaited(controller.reload()),
      onGone: () => unawaited(controller.reload()),
    );
  }
}

Future<void> startCommand(
  BuildContext context,
  WidgetRef ref,
  TargetKey key,
  CommandAction action,
) {
  final controller = ref.read(sonarrActionsProvider(key).notifier);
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

Future<void> openFlow(
  WidgetRef ref,
  TargetKey key,
  Future<void> Function() open,
) async {
  final controller = ref.read(sonarrActionsProvider(key).notifier);
  await open();
  await controller.reload();
}

Future<void> _openDeleteFlow(
  BuildContext context,
  WidgetRef ref,
  TargetKey key,
  Future<bool> Function() open,
) async {
  final deleted = await open();
  if (deleted && context.mounted && await Navigator.maybePop(context)) return;
  await ref.read(sonarrActionsProvider(key).notifier).reload();
}

Future<void> deleteEpisodeFile(
  BuildContext context,
  WidgetRef ref,
  SonarrSources sources,
  Episode episode,
  MediaFile file,
) async {
  final strings = SonarrLocalizations.of(context);
  final code = episodeLabel(context, strings, episode);
  final confirmed = await showConfirmDialog(
    context,
    title: strings.deleteFileTitle,
    target: file.path,
    consequence: strings.deleteFileConsequence(switch (episode.parentTitle) {
      final series? => strings.fileOfEpisode(series, code),
      null => code,
    }),
    confirmLabel: strings.deleteFile,
  );
  if (!confirmed || !context.mounted) return;

  final now = ref.read(episodeProvider((sources, episode.ref)));
  final stillListed = switch (now) {
    ViewData(:final value, staleness: null) =>
      value.file?.id == file.id && value.file?.path == file.path,
    _ => false,
  };
  if (!stillListed) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(strings.fileChanged)));
    return;
  }
  final controller = ref.read(
    sonarrActionsProvider((sources, MediaTarget(episode.ref))).notifier,
  );
  await runAction<void>(
    context,
    action: () => controller.deleteFile(file),
    acceptedMessage: strings.fileDeleted,
    onRefresh: () {},
    onGone: () {},
  );
}

enum _MenuEntry { edit, files, rename, refresh, rescan, colourKey, delete }

class SeriesMenu extends ConsumerWidget {
  const SeriesMenu({
    required this.sources,
    required this.series,
    required this.isStale,
    super.key,
  });

  final SonarrSources sources;

  final ItemRef series;

  final bool isStale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SonarrLocalizations.of(context);
    final target = MediaTarget(series);
    final key = (sources, target);
    final commands = ref.watch(
      sonarrActionsProvider(key).select((state) => state.commands),
    );
    final navigator = sources.navigator;

    PopupMenuItem<_MenuEntry> item(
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
      onSelected: (entry) => unawaited(switch (entry) {
        _MenuEntry.edit => openFlow(ref, key, () => navigator.openEdit(series)),
        _MenuEntry.files => context.push<void>(filesRoute(series).location),
        _MenuEntry.rename => openFlow(
          ref,
          key,
          () => openRenamePreview(context, sources, series),
        ),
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
        _MenuEntry.colourKey => showColourKey(context),
        _MenuEntry.delete => _openDeleteFlow(
          context,
          ref,
          key,
          () => navigator.openDelete(series),
        ),
      }),
      itemBuilder: (context) => [
        item(_MenuEntry.edit, strings.editSeries),
        item(_MenuEntry.files, strings.manageFiles),
        item(_MenuEntry.rename, strings.renameFilesEntry),
        if (sources.commands.supports(CommandAction.refresh, target))
          item(
            _MenuEntry.refresh,
            strings.refreshMetadata,
            command: CommandAction.refresh,
          ),
        if (sources.commands.supports(CommandAction.rescan, target))
          item(
            _MenuEntry.rescan,
            strings.rescanFiles,
            command: CommandAction.rescan,
          ),
        item(_MenuEntry.colourKey, strings.colourKey),
        item(_MenuEntry.delete, strings.deleteSeries),
      ],
    );
  }
}
