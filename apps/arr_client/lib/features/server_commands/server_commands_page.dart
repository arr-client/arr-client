library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../status/status_row.dart';
import 'server_commands_controller.dart';
import 'server_commands_state.dart';

Future<void> openServerCommands(
  BuildContext context,
  List<({String id, String name})> services,
) => Navigator.of(context, rootNavigator: true).push(
  MaterialPageRoute<void>(
    builder: (context) => ServerCommandsPage(services: services),
  ),
);

extension LibraryCommandLook on LibraryCommand {
  String label(AppLocalizations strings) => switch (this) {
    LibraryCommand.refreshAll => strings.serverCommandRefreshAll,
    LibraryCommand.rssSync => strings.serverCommandRssSync,
    LibraryCommand.searchMissing => strings.serverCommandSearchMissing,
  };

  String hint(AppLocalizations strings) => switch (this) {
    LibraryCommand.refreshAll => strings.serverCommandRefreshAllHint,
    LibraryCommand.rssSync => strings.serverCommandRssSyncHint,
    LibraryCommand.searchMissing => strings.serverCommandSearchMissingHint,
  };

  IconData get icon => switch (this) {
    LibraryCommand.refreshAll => Icons.sync,
    LibraryCommand.rssSync => Icons.rss_feed,
    LibraryCommand.searchMissing => Icons.search,
  };
}

class ServerCommandsPage extends StatelessWidget {
  const ServerCommandsPage({required this.services, super.key});

  final List<({String id, String name})> services;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.serverCommandsTitle)),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final margin = screenMargin(constraints.maxWidth);
          return ListView(
            padding: EdgeInsets.fromLTRB(margin, 8, margin, 24),
            children: [
              Text(strings.serverCommandsNote),
              for (final service in services) ...[
                if (services.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Semantics(
                      header: true,
                      child: Text(
                        strings.serverCommandsOn(service.name),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ),
                ServerCommandTiles(
                  key: ValueKey(service.id),
                  instanceId: service.id,
                  name: service.name,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class ServerCommandTiles extends ConsumerWidget {
  const ServerCommandTiles({
    required this.instanceId,
    required this.name,
    super.key,
  });

  final String instanceId;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final state = ref.watch(serverCommandsProvider(instanceId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.readFailure case final failure?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    strings.serverCommandReadFailed(
                      name,
                      failureMessage(context, failure),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => unawaited(
                    ref
                        .read(serverCommandsProvider(instanceId).notifier)
                        .check(),
                  ),
                  child: Text(strings.serverCommandReadAgain),
                ),
              ],
            ),
          ),
        for (final command in LibraryCommand.values)
          _Tile(
            key: ValueKey(command),
            instanceId: instanceId,
            name: name,
            command: command,
          ),
      ],
    );
  }
}

class _Tile extends ConsumerWidget {
  const _Tile({
    required this.instanceId,
    required this.name,
    required this.command,
    super.key,
  });

  final String instanceId;
  final String name;
  final LibraryCommand command;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final state = ref.watch(serverCommandsProvider(instanceId));
    final phase = state.phase(command);
    final busy = phase.busy;
    final run = state.runs[command];
    final title = command.label(strings);
    final detail = switch (phase) {
      ServerCommandPhase.failed =>
        run?.command?.message?.isNotEmpty ?? false
            ? run!.command!.message
            : switch (run?.failure) {
                final failure? => failureMessage(context, failure),
                null => null,
              },
      ServerCommandPhase.unknown =>
        run != null && run.lost
            ? strings.serverCommandLost
            : switch (run?.failure) {
                final failure? => failureMessage(context, failure),
                null => null,
              },
      ServerCommandPhase.queued ||
      ServerCommandPhase.running => strings.serverCommandWaits,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          key: ValueKey('start ${command.name}'),
          minTileHeight: 56,
          contentPadding: EdgeInsets.zero,
          leading: Icon(command.icon),
          title: Text(title),
          subtitle: Text(command.hint(strings)),
          enabled: !busy,
          onTap: busy
              ? null
              : () => unawaited(_run(context, ref, strings, title)),
        ),
        ?_status(context, phase, title, detail),
      ],
    );
  }

  Widget? _status(
    BuildContext context,
    ServerCommandPhase phase,
    String title,
    String? detail,
  ) {
    final strings = AppLocalizations.of(context);
    final tones = ItemStateColors.ofContext(context);
    final (tone, icon, word) = switch (phase) {
      ServerCommandPhase.idle => (null, null, null),
      ServerCommandPhase.sending => (
        tones.unreleased,
        Icons.schedule,
        strings.serverCommandSending,
      ),
      ServerCommandPhase.queued => (
        tones.unreleased,
        Icons.schedule,
        strings.serverCommandQueued,
      ),
      ServerCommandPhase.running => (
        tones.downloading,
        Icons.autorenew,
        strings.serverCommandRunning,
      ),
      ServerCommandPhase.succeeded => (
        tones.downloaded,
        Icons.check_circle_outline,
        strings.serverCommandDone,
      ),
      ServerCommandPhase.failed => (
        tones.missing,
        Icons.error_outline,
        strings.serverCommandFailed,
      ),
      ServerCommandPhase.unknown => (
        tones.needsAttention,
        Icons.help_outline,
        strings.serverCommandUnknown,
      ),
    };
    if (tone == null || icon == null || word == null) return null;
    return Semantics(
      liveRegion: true,
      container: true,
      child: StatusRow(
        key: ValueKey('state ${command.name}'),
        colors: stateColors(tone),
        icon: icon,
        word: word,
        title: title,
        lines: [?detail],
        sentence: [word, title, ?detail].join('. '),
      ),
    );
  }

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations strings,
    String title,
  ) async {
    final controller = ref.read(serverCommandsProvider(instanceId).notifier);
    if (!controller.beginAsking(command)) return;
    try {
      await _ask(context, controller, strings, title);
    } finally {
      controller.endAsking(command);
    }
  }

  Future<void> _ask(
    BuildContext context,
    ServerCommandsController controller,
    AppLocalizations strings,
    String title,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final String body;
    final String confirm;
    final String heading;
    switch (command) {
      case LibraryCommand.refreshAll:
        heading = strings.serverCommandRefreshAllTitle;
        body = strings.serverCommandRefreshAllBody(name);
        confirm = strings.serverCommandRefreshAllConfirm;
      case LibraryCommand.rssSync:
        heading = strings.serverCommandRssSyncTitle;
        body = strings.serverCommandRssSyncBody(name);
        confirm = strings.serverCommandRssSyncConfirm;
      case LibraryCommand.searchMissing:
        final count = await controller.missingEpisodes();
        if (!context.mounted) return;
        if (count == 0) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(strings.serverCommandSearchMissingBodyNone(name)),
            ),
          );
          return;
        }
        heading = strings.serverCommandSearchMissingTitle;
        body = count == null
            ? strings.serverCommandSearchMissingBodyUnknown(name)
            : strings.serverCommandSearchMissingBody(count, name);
        confirm = strings.serverCommandSearchMissingConfirm;
    }
    final confirmed = await showConfirmDialog(
      context,
      title: heading,
      target: name,
      consequence: body,
      confirmLabel: confirm,
      destructive: false,
    );
    if (!confirmed) return;
    final result = await controller.start(command);
    if (!messenger.mounted) return;
    final failed = result is CommandNotStarted;
    final message = switch (result) {
      CommandStarted() => strings.serverCommandStarted(title, name),
      CommandAlreadyRunning() => strings.serverCommandAlready(title, name),
      CommandNotStarted(failure: OutcomeUnknown()) =>
        strings.serverCommandNotKnown(title, name),
      CommandNotStarted(:final failure) => strings.titleProblem(
        name,
        failureMessage(messenger.context, failure),
      ),
    };
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(content: Text(message), persist: failed, showCloseIcon: failed),
    );
  }
}
