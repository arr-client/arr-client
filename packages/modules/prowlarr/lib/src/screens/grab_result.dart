library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import '../models/setup_records.dart';
import 'grabs.dart';
import 'prowlarr_source.dart';
import 'result_filter.dart';
import 'setup_controller.dart';
import 'swarm.dart';

Future<void> grabResult(
  BuildContext context,
  WidgetRef ref,
  ProwlarrSource source,
  String name,
  Release release,
) async {
  final strings = ProwlarrLocalizations.of(context);
  final grabs = ref.read(grabsProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);
  final title = releaseTitle(context, release);
  final mark = ref.read(grabsProvider)[grabKey(source.instanceId, release)];
  if (mark == GrabMark.sending || mark == GrabMark.accepted) return;
  final key = grabKey(source.instanceId, release);
  if (!grabs.beginConfirm(key)) return;

  final chosen = ValueNotifier<ProwlarrDownloadClient?>(null);
  final unknown = mark == GrabMark.unknown;
  final confirmed = await showConfirmDialog(
    context,
    title: unknown ? strings.grabAgainTitle : strings.grabTitle,
    target: [title, ?releaseIndexerName(release)].join('\n'),
    consequence: [
      if (unknown) strings.grabUnknown,
      strings.grabOnce,
      if (swarmOf(release) == Swarm.dead) strings.grabDeadNote,
    ].join('\n'),
    confirmLabel: unknown ? strings.grabAgainButton : strings.grabButton,
    destructive: false,
    options: _ClientChoice(source: source, release: release, chosen: chosen),
  );
  grabs.endConfirm(key);
  if (!confirmed) return;

  final now = ref.read(grabsProvider)[key];
  if (now != mark) {
    if (now == GrabMark.sending || now == GrabMark.accepted) return;
    if (context.mounted) {
      await grabResult(context, ref, source, name, release);
    }
    return;
  }

  if (!context.mounted) {
    if (messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text(strings.grabServiceChanged(name))),
      );
    }
    return;
  }

  final client = chosen.value;
  final sending = grabs.grab(source, release, downloadClientId: client?.id);
  if (sending == null) return;
  ServiceFailure? failure;
  await runAction<void>(
    context,
    action: () async {
      final result = await sending;
      if (result case Err(:final error)) failure = error;
      return result;
    },
    acceptedMessage: client == null
        ? strings.grabAccepted(name, title)
        : strings.grabAcceptedVia(name, title, client.name),
    describeFailure: (message) => _via(strings, client, switch (failure) {
      OutcomeUnknown() => strings.grabOutcomeUnknown(title, name),
      NotFound() => strings.grabFailed(title, strings.grabExpired),
      Conflict(:final messages) => strings.grabFailed(
        title,
        grabConflictText(strings, messages),
      ),
      ServerError(statusCode: 500) => strings.grabFailed(
        title,
        strings.grabHandoffFailed,
      ),
      Validation() => strings.grabFailed(title, strings.grabRefused),
      _ => strings.grabFailed(title, message),
    }),
    onRefresh: () {},
  );
}

String _via(
  ProwlarrLocalizations strings,
  ProwlarrDownloadClient? client,
  String message,
) => client == null ? message : strings.grabVia(message, client.name);

class _ClientChoice extends ConsumerWidget {
  const _ClientChoice({
    required this.source,
    required this.release,
    required this.chosen,
  });

  final ProwlarrSource source;
  final Release release;
  final ValueNotifier<ProwlarrDownloadClient?> chosen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ProwlarrLocalizations.of(context);
    final theme = Theme.of(context);
    final clients = ref.watch(downloadClientsProvider(source));
    final Widget body;
    switch (clients) {
      case ViewLoading():
        body = Text(strings.grabClientReading);
      case ViewError():
        body = Text(strings.grabClientsUnread);
      case ViewData(:final value):
        final offered = clientsFor(value, release.protocol);
        if (release.protocol == DownloadProtocol.unknown) {
          body = Text(strings.grabClientsProtocolUnknown);
        } else if (offered.isEmpty) {
          body = Text(strings.grabClientsNone);
        } else {
          body = ValueListenableBuilder(
            valueListenable: chosen,
            builder: (context, current, _) => RadioGroup<int?>(
              groupValue: current?.id,
              onChanged: (id) => chosen.value = offered
                  .where((client) => client.id == id)
                  .firstOrNull,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RadioListTile<int?>(
                    contentPadding: EdgeInsets.zero,
                    value: null,
                    title: Text(strings.grabClientDefault),
                    subtitle: Text(strings.grabClientDefaultNote),
                  ),
                  for (final client in offered)
                    RadioListTile<int?>(
                      contentPadding: EdgeInsets.zero,
                      value: client.id,
                      title: Text(switch (client.priority) {
                        final priority? => strings.grabClientOption(
                          client.name,
                          priority,
                        ),
                        null => strings.grabClientOptionBare(client.name),
                      }),
                    ),
                ],
              ),
            ),
          );
        }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            strings.grabClientHeading,
            style: theme.textTheme.titleSmall,
          ),
        ),
        const SizedBox(height: 8),
        body,
      ],
    );
  }
}

final _clientRejected = RegExp(
  r'^download client rejected release:?\s*',
  caseSensitive: false,
);

String grabConflictText(ProwlarrLocalizations strings, List<String> messages) {
  final message = messages.firstOrNull;
  if (message == null) return strings.grabRefusedBare;
  final lead = _clientRejected.firstMatch(message);
  if (lead != null) {
    final detail = message.substring(lead.end).trim();
    return detail.isEmpty
        ? strings.grabClientRejectedBare
        : strings.grabClientRejected(detail);
  }
  if (message.trim().toLowerCase().replaceAll(RegExp(r'\.$'), '') ==
      'getting release from indexer failed') {
    return strings.grabIndexerFailed;
  }
  return strings.grabConflictMessage(message);
}
