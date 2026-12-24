library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/files.dart';
import '../l10n/generated/readarr_localizations.dart';
import 'files_preview_page.dart';
import 'readarr_actions_controller.dart';
import 'readarr_controllers.dart';
import 'readarr_sources.dart';

class ReadarrActionsScope extends ConsumerWidget {
  const ReadarrActionsScope({
    required this.sources,
    required this.target,
    required this.child,
    super.key,
  });

  final ReadarrSources sources;

  final MediaTarget target;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = readarrActionsProvider((sources, target));
    ref.listen(provider, (_, _) {});
    return RouteCurrentListener(
      onChanged: (current) => ref.read(provider.notifier).shown = current,
      child: child,
    );
  }
}

class ReadarrActions extends ConsumerWidget {
  const ReadarrActions({
    required this.sources,
    required this.target,
    required this.monitored,
    required this.isStale,
    this.searchInHeader = false,
    this.showProgress = true,
    super.key,
  });

  final ReadarrSources sources;

  final MediaTarget target;

  final bool monitored;

  final bool isStale;

  final bool searchInHeader;

  final bool showProgress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ReadarrLocalizations.of(context);
    final key = (sources, target);
    final state = ref.watch(readarrActionsProvider(key));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
                        _startCommand(context, ref, key, CommandAction.search),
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
        if (showProgress) AuthorCommandProgress(sources, target),
      ],
    );
  }

  Future<void> _setMonitored(
    BuildContext context,
    WidgetRef ref,
    bool monitored,
  ) {
    final strings = ReadarrLocalizations.of(context);
    final controller = ref.read(
      readarrActionsProvider((sources, target)).notifier,
    );
    final (on, off) = target.item.kind == MediaKind.book
        ? (strings.bookMonitorOnAccepted, strings.bookMonitorOffAccepted)
        : (strings.authorMonitorOnAccepted, strings.authorMonitorOffAccepted);
    return runAction<void>(
      context,
      action: () => controller.setMonitored(monitored),
      acceptedMessage: monitored ? on : off,
      onRefresh: () => unawaited(controller.reload()),
      onGone: () => unawaited(controller.reload()),
    );
  }
}

class AuthorCommandProgress extends ConsumerWidget {
  const AuthorCommandProgress(this.sources, this.target, {super.key});

  final ReadarrSources sources;

  final MediaTarget target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final commands = ref.watch(
      readarrActionsProvider((sources, target)).select((s) => s.commands),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final action in CommandAction.values)
          if (commands[action] case final progress?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: CommandProgressView(action: action, progress: progress),
            ),
      ],
    );
  }
}

Future<void> startReadarrCommand(
  BuildContext context,
  WidgetRef ref,
  ReadarrSources sources,
  MediaTarget target,
  CommandAction action,
) => _startCommand(context, ref, (sources, target), action);

class BookUpgradeLine extends ConsumerWidget {
  const BookUpgradeLine({
    required this.sources,
    required this.book,
    required this.files,
    required this.isStale,
    super.key,
  });

  final ReadarrSources sources;

  final Book book;

  final ViewState<List<MediaFile>> files;

  final bool isStale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = switch (files) {
      ViewData(:final value) => value,
      ViewLoading() || ViewError() => null,
    };
    final below = read?.belowCutoff ?? 0;
    if (below == 0) return const SizedBox.shrink();
    final target = MediaTarget(book.ref);
    final key = (sources, target);
    final busy = ref.watch(
      readarrActionsProvider(
        key,
      ).select((state) => state.commands[CommandAction.search]?.busy ?? false),
    );
    final canSearch = sources.commands.supports(CommandAction.search, target);
    return UpgradeLine(
      below: below,
      title: [?book.parentTitle, book.title].join(' - '),
      onSearch: !canSearch || isStale || busy
          ? null
          : () => unawaited(
              _startCommand(context, ref, key, CommandAction.search),
            ),
    );
  }
}

Future<void> _startCommand(
  BuildContext context,
  WidgetRef ref,
  TargetKey key,
  CommandAction action,
) {
  final controller = ref.read(readarrActionsProvider(key).notifier);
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
  final controller = ref.read(readarrActionsProvider(key).notifier);
  await open();
  await controller.reload();
}

Future<void> openAuthorEdit(
  WidgetRef ref,
  ReadarrSources sources,
  ItemRef item,
) => _openFlow(ref, (
  sources,
  MediaTarget(item),
), () => sources.navigator.openEdit(item));

Future<void> _openDeleteFlow(
  BuildContext context,
  WidgetRef ref,
  TargetKey key,
  Future<bool> Function() open,
) async {
  final deleted = await open();
  if (deleted && context.mounted && await Navigator.maybePop(context)) return;
  await ref.read(readarrActionsProvider(key).notifier).reload();
}

Future<void> deleteBookFile(
  BuildContext context,
  WidgetRef ref,
  ReadarrSources sources,
  Book book,
  MediaFile file,
) async {
  final strings = ReadarrLocalizations.of(context);
  final confirmed = await showConfirmDialog(
    context,
    title: strings.deleteFileTitle,
    target: file.path,
    consequence: strings.deleteFileConsequence(book.title),
    confirmLabel: strings.deleteFile,
  );
  if (!confirmed || !context.mounted) return;

  final stillListed = switch (ref.read(filesProvider((sources, book.ref)))) {
    ViewData(:final value, staleness: null) => value.any(
      (now) => now.id == file.id && now.path == file.path,
    ),
    _ => false,
  };
  if (!stillListed) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(strings.fileChanged)));
    return;
  }
  final controller = ref.read(
    readarrActionsProvider((sources, MediaTarget(book.ref))).notifier,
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

class ReadarrMenu extends ConsumerWidget {
  const ReadarrMenu({
    required this.sources,
    required this.item,
    required this.isStale,
    this.author,
    super.key,
  });

  final ReadarrSources sources;

  final ItemRef item;

  final ItemRef? author;

  final bool isStale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ReadarrLocalizations.of(context);
    final target = MediaTarget(item);
    final key = (sources, target);
    final commands = ref.watch(
      readarrActionsProvider(key).select((state) => state.commands),
    );
    final navigator = sources.navigator;
    final isBook = item.kind == MediaKind.book;
    final owner = isBook ? author : item;
    final (renameLabel, renames) = switch (ref
        .watch(renamingProvider(sources))
        .value) {
      Ok() => (strings.previewRename, true),
      Err(error: RenamingRefused(unread: null)) => (
        strings.previewRenameOff,
        false,
      ),
      Err() => (strings.previewRenameUnread, false),
      null => (strings.previewRename, false),
    };

    Future<void> preview(FileJob job) async {
      if (owner == null) return;
      await openFilesPreview(
        context,
        sources: sources,
        job: job,
        author: owner,
        book: isBook ? item : null,
      );
    }

    PopupMenuItem<_MenuEntry> entry(
      _MenuEntry value,
      String label, {
      CommandAction? command,
      bool enabled = true,
    }) => PopupMenuItem(
      value: value,
      enabled: enabled && !(commands[command]?.busy ?? false),
      child: Text(label),
    );

    return PopupMenuButton<_MenuEntry>(
      tooltip: strings.moreActions,
      enabled: !isStale,
      onSelected: (chosen) => unawaited(switch (chosen) {
        _MenuEntry.edit => _openFlow(ref, key, () => navigator.openEdit(item)),
        _MenuEntry.refresh => _startCommand(
          context,
          ref,
          key,
          CommandAction.refresh,
        ),
        _MenuEntry.rescan => _startCommand(
          context,
          ref,
          key,
          CommandAction.rescan,
        ),
        _MenuEntry.previewRename => preview(FileJob.rename),
        _MenuEntry.previewRetag => preview(FileJob.retag),
        _MenuEntry.delete => _openDeleteFlow(
          context,
          ref,
          key,
          () => navigator.openDelete(item),
        ),
      }),
      itemBuilder: (context) => [
        if (!isBook) entry(_MenuEntry.edit, strings.editAuthor),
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
        if (owner != null) ...[
          entry(_MenuEntry.previewRename, renameLabel, enabled: renames),
          entry(_MenuEntry.previewRetag, strings.previewRetag),
        ],
        entry(
          _MenuEntry.delete,
          isBook ? strings.deleteBook : strings.deleteAuthor,
        ),
      ],
    );
  }
}
