import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'manual_import_controller.dart';

class ImportStatus extends StatelessWidget {
  const ImportStatus({
    required this.instanceName,
    required this.state,
    required this.controller,
    super.key,
  });

  final String instanceName;
  final ManualImportState state;
  final ManualImportController controller;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);

    Widget notice(
      List<String> lines, {
      String? action,
      VoidCallback? onAction,
      bool running = false,
    }) => Card.filled(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      color: theme.colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(liveRegion: true, child: Text(lines.join('\n'))),
            if (running) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(semanticsLabel: lines.first),
            ],
            if (action != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(onPressed: onAction, child: Text(action)),
              ),
          ],
        ),
      ),
    );

    Widget loadFailure(String what, ServiceFailure failure) => notice(
      [what, failureMessage(context, failure)],
      action: strings.manualImportRetry,
      onAction: () => unawaited(controller.retry()),
    );

    Widget alert(String text) => Card.filled(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Semantics(
          liveRegion: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.error_outline,
                color: theme.colorScheme.onErrorContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(color: theme.colorScheme.onErrorContainer),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final command = state.command;
    final loss = state.loss;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.outcomeUnknown)
          notice([strings.manualImportSendUnknown(instanceName)]),
        if (command != null)
          switch (command.outcome) {
            CommandOutcome.pending => switch (state.commandFailure) {
              null => notice([
                strings.manualImportRunning(instanceName),
              ], running: true),
              final failure => notice(
                [
                  strings.manualImportRunning(instanceName),
                  strings.manualImportProgressFailed,
                  failureMessage(context, failure),
                ],
                action: strings.manualImportCheckAgain,
                onAction: () => unawaited(controller.checkCommand()),
              ),
            },
            CommandOutcome.succeeded when loss != null =>
              const SizedBox.shrink(),
            CommandOutcome.succeeded => notice([
              strings.manualImportSucceeded(instanceName),
              if (state.lossUnchecked) strings.manualImportFilesUnchecked,
            ]),
            CommandOutcome.failed => notice([
              strings.manualImportFailed(instanceName),
              ?command.message,
            ]),
            CommandOutcome.unknown => notice([
              strings.manualImportOutcomeUnknown(instanceName),
            ]),
          },
        if (loss != null)
          alert(
            strings.manualImportLoss(loss.deleted, loss.imported, instanceName),
          ),
        if (!state.isStale) ...[
          if (state.itemsFailure case final failure?)
            loadFailure(strings.manualImportItemsFailed, failure),
          if (state.choicesFailure case final failure?)
            loadFailure(strings.manualImportChoicesFailed, failure),
          if (state.childFailures.values.firstOrNull case final failure?)
            loadFailure(switch (state.kind) {
              ImportKind.music => strings.manualImportAlbumsFailed,
              ImportKind.book => strings.manualImportBooksFailed,
              ImportKind.movie ||
              ImportKind.series => strings.manualImportEpisodesFailed,
            }, failure),
          if (state.releaseFailures.values.firstOrNull case final failure?)
            loadFailure(strings.manualImportTracksFailed, failure),
          if (state.bookFileFailures.values.firstOrNull case final failure?)
            loadFailure(strings.manualImportBookFilesFailed, failure),
          if (state.editionFailures.values.firstOrNull case final failure?)
            loadFailure(strings.manualImportEditionsFailed, failure),
        ],
      ],
    );
  }
}
