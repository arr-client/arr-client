/// What the user can do on the author and book screens (spec stories 5 and 8):
/// the controls, and what each says about how it went. Nothing is sent a second
/// time.
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import 'readarr_actions_controller.dart';
import 'readarr_controllers.dart';
import 'readarr_sources.dart';

/// Keeps the actions on [target] for as long as the screen is shown, although
/// their controls may scroll away, and says when the screen is covered.
class ReadarrActionsScope extends ConsumerWidget {
  /// Creates the scope of a screen.
  const ReadarrActionsScope({
    required this.sources,
    required this.target,
    required this.child,
    super.key,
  });

  /// The instance's.
  final ReadarrSources sources;

  /// An author or book.
  final MediaTarget target;

  /// The screen.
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

/// The monitoring switch, the searches and how the started tasks are doing.
///
/// They must be below a [ReadarrActionsScope] of the same target.
class ReadarrActions extends ConsumerWidget {
  /// Creates the actions on [target].
  const ReadarrActions({
    required this.sources,
    required this.target,
    required this.monitored,
    required this.isStale,
    super.key,
  });

  /// The instance's.
  final ReadarrSources sources;

  /// An author or book.
  final MediaTarget target;

  /// Whether the server monitors it.
  final bool monitored;

  /// Whether what is shown may be out of date, so that nothing is changed.
  final bool isStale;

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
            if (sources.commands.supports(CommandAction.search, target))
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

/// Starts [action] on the target of [key] and says whether it was accepted.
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

/// Opens a flow of the app and, once it is closed, reads from the server again,
/// as the flow may have changed or deleted what is shown.
Future<void> _openFlow(
  WidgetRef ref,
  TargetKey key,
  Future<void> Function() open,
) async {
  final controller = ref.read(readarrActionsProvider(key).notifier);
  await open();
  await controller.reload();
}

/// Opens the delete flow and, once it is closed, leaves the screen if the item
/// was deleted, or else reads it again, as the flow may have changed it.
/// Reading a deleted item again would only find it gone.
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

/// Asks for confirmation naming [file], then deletes it from the instance that
/// listed it as a file of [book].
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

  // The screen may have been read again while the dialog was open.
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
    // The controller reads the book again itself, and holds the buttons back
    // until it has.
    onRefresh: () {},
    // The file is gone: the path names it. The controller reads again for
    // that too; this says that [NotFound] is not about something else.
    onGone: () {},
  );
}

/// What the menu of a screen offers.
enum _MenuEntry { edit, refresh, rescan, delete }

/// The less frequent actions on an author or book, in the app bar.
///
/// A book has no settings of its own beyond monitoring, which its switch
/// changes: its profiles and tags are the author's.
class ReadarrMenu extends ConsumerWidget {
  /// Creates the menu of [item].
  const ReadarrMenu({
    required this.sources,
    required this.item,
    required this.isStale,
    super.key,
  });

  /// The instance's.
  final ReadarrSources sources;

  /// The author or book.
  final ItemRef item;

  /// Whether the item may be out of date, so that nothing is changed.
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
        entry(
          _MenuEntry.delete,
          isBook ? strings.deleteBook : strings.deleteAuthor,
        ),
      ],
    );
  }
}
