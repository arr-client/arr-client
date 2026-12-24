library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/radarr_localizations.dart';
import '../models/file_change.dart';
import 'movie_actions_controller.dart';
import 'movie_detail_controller.dart';
import 'movie_file_edit_page.dart';
import 'rename_page.dart';

class MovieActions extends ConsumerWidget {
  const MovieActions({
    required this.source,
    required this.movie,
    required this.isStale,
    this.searchInHeader = false,
    super.key,
  });

  final MovieDetailSource source;

  final Movie movie;

  final bool isStale;

  final bool searchInHeader;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = RadarrLocalizations.of(context);
    final provider = movieActionsProvider(source);
    final state = ref.watch(provider);
    final target = MediaTarget(movie.ref);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonitorSwitch(
          value: state.monitored ?? movie.monitored,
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
                source.commands.supports(CommandAction.search, target))
              FilledButton.icon(
                icon: const Icon(Icons.search),
                label: Text(strings.movieAutomaticSearch),
                onPressed:
                    isStale ||
                        (state.commands[CommandAction.search]?.busy ?? false)
                    ? null
                    : () => unawaited(
                        startMovieCommand(
                          context,
                          ref,
                          source,
                          CommandAction.search,
                        ),
                      ),
              ),
            OutlinedButton.icon(
              icon: const Icon(Icons.manage_search),
              label: Text(strings.movieInteractiveSearch),
              onPressed: isStale
                  ? null
                  : () => unawaited(
                      openMovieFlow(
                        ref,
                        source,
                        () => source.instance.navigator.openReleases(target),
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
    final strings = RadarrLocalizations.of(context);
    final controller = ref.read(movieActionsProvider(source).notifier);
    return runAction<void>(
      context,
      action: () => controller.setMonitored(monitored),
      acceptedMessage: monitored
          ? strings.movieMonitorOnAccepted
          : strings.movieMonitorOffAccepted,
      onRefresh: () => unawaited(controller.reload()),
      onGone: () => unawaited(controller.reload()),
    );
  }
}

Future<void> startMovieCommand(
  BuildContext context,
  WidgetRef ref,
  MovieDetailSource source,
  CommandAction action,
) {
  final controller = ref.read(movieActionsProvider(source).notifier);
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

Future<void> openMovieFlow(
  WidgetRef ref,
  MovieDetailSource source,
  Future<void> Function() open,
) async {
  final controller = ref.read(movieActionsProvider(source).notifier);
  await open();
  await controller.reload();
}

Future<void> openMovieDeleteFlow(
  BuildContext context,
  WidgetRef ref,
  MovieDetailSource source,
  Future<bool> Function() open,
) async {
  final deleted = await open();
  if (deleted && context.mounted && await Navigator.maybePop(context)) return;
  await ref.read(movieActionsProvider(source).notifier).reload();
}

Future<void> deleteMovieFile(
  BuildContext context,
  WidgetRef ref,
  MovieDetailSource source,
  Movie movie,
  MediaFile file,
) async {
  final strings = RadarrLocalizations.of(context);
  final confirmed = await showConfirmDialog(
    context,
    title: strings.movieDeleteFileTitle,
    target: file.path,
    consequence: strings.movieDeleteFileConsequence(movie.title),
    confirmLabel: strings.movieDeleteFile,
  );
  if (!confirmed || !context.mounted) return;

  final detail = ref.read(movieDetailProvider(source));
  final stillListed = switch ((detail.movie, detail.files)) {
    (ViewData(staleness: null), ViewData(:final value, staleness: null)) =>
      value.any((now) => now.id == file.id && now.path == file.path),
    _ => false,
  };
  if (!stillListed) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(strings.movieFileChanged)));
    return;
  }
  final controller = ref.read(movieActionsProvider(source).notifier);
  await runAction<void>(
    context,
    action: () => controller.deleteFile(file),
    acceptedMessage: strings.movieFileDeleted,
    onRefresh: () {},
    onGone: () {},
  );
}

String _changeSummary(RadarrLocalizations strings, FileChange change) => [
  if (change.quality case final quality?)
    strings.movieFileQualityTo(quality.quality.name),
  if (change.languages case final languages?)
    strings.movieFileLanguagesTo(
      languages
          .map((language) => language.name)
          .join(strings.movieListSeparator),
    ),
  if (change.releaseGroup case final group?)
    strings.movieFileReleaseGroupTo(group),
].join(strings.movieListSeparator);

Future<void> editMovieFile(
  BuildContext context,
  WidgetRef ref,
  MovieDetailSource source,
  Movie movie,
  MediaFile file,
) async {
  final strings = RadarrLocalizations.of(context);
  final change = await Navigator.of(context).push<FileChange>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (context) => MovieFileEditPage(source: source),
    ),
  );
  if (change == null || !context.mounted) return;
  final confirmed = await showConfirmDialog(
    context,
    title: strings.movieFileChangeConfirmTitle,
    target: file.path,
    consequence: strings.movieFileChangeConsequence(
      _changeSummary(strings, change),
      movie.title,
    ),
    confirmLabel: strings.movieFileChangeConfirm,
    destructive: false,
  );
  if (!confirmed || !context.mounted) return;

  final detail = ref.read(movieDetailProvider(source));
  final stillListed = switch ((detail.movie, detail.files)) {
    (ViewData(staleness: null), ViewData(:final value, staleness: null)) =>
      value.any((now) => now.id == file.id && now.path == file.path),
    _ => false,
  };
  if (!stillListed) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(strings.movieFileEditOutOfDate)));
    return;
  }
  final controller = ref.read(movieActionsProvider(source).notifier);
  if (ref.read(movieActionsProvider(source)).fileBusy) return;
  await runAction<void>(
    context,
    action: () => controller.editFile(file, change),
    acceptedMessage: strings.movieFileChangedDone,
    onRefresh: () {},
    onGone: () {},
  );
}

enum _MenuEntry { edit, rename, refresh, rescan, delete }

class MovieMenu extends ConsumerWidget {
  const MovieMenu({
    required this.source,
    required this.movie,
    required this.isStale,
    super.key,
  });

  final MovieDetailSource source;

  final Movie movie;

  final bool isStale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = RadarrLocalizations.of(context);
    final commands = ref.watch(
      movieActionsProvider(source).select((state) => state.commands),
    );
    final target = MediaTarget(movie.ref);
    final navigator = source.instance.navigator;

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
      tooltip: strings.movieMoreActions,
      enabled: !isStale,
      onSelected: (entry) => unawaited(switch (entry) {
        _MenuEntry.edit => openMovieFlow(
          ref,
          source,
          () => navigator.openEdit(movie.ref),
        ),
        _MenuEntry.rename => openMovieFlow(
          ref,
          source,
          () => openRenamePreview(context, source),
        ),
        _MenuEntry.refresh => startMovieCommand(
          context,
          ref,
          source,
          CommandAction.refresh,
        ),
        _MenuEntry.rescan => startMovieCommand(
          context,
          ref,
          source,
          CommandAction.rescan,
        ),
        _MenuEntry.delete => openMovieDeleteFlow(
          context,
          ref,
          source,
          () => navigator.openDelete(movie.ref),
        ),
      }),
      itemBuilder: (context) => [
        item(_MenuEntry.edit, strings.movieEdit),
        item(_MenuEntry.rename, strings.movieRenameEntry),
        if (source.commands.supports(CommandAction.refresh, target))
          item(
            _MenuEntry.refresh,
            strings.movieRefreshMetadata,
            command: CommandAction.refresh,
          ),
        if (source.commands.supports(CommandAction.rescan, target))
          item(
            _MenuEntry.rescan,
            strings.movieRescanFiles,
            command: CommandAction.rescan,
          ),
        item(_MenuEntry.delete, strings.movieDelete),
      ],
    );
  }
}
