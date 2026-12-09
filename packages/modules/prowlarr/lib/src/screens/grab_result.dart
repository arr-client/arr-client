library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import 'grabs.dart';
import 'prowlarr_source.dart';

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

  if (mark == GrabMark.unknown) {
    final confirmed = await showConfirmDialog(
      context,
      title: strings.grabAgainTitle,
      target: [title, ?releaseIndexerName(release)].join('\n'),
      consequence: strings.grabUnknown,
      confirmLabel: strings.grabAgainButton,
      destructive: false,
    );
    if (!confirmed) return;
  }

  if (!context.mounted) {
    if (messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text(strings.grabServiceChanged(name))),
      );
    }
    return;
  }

  final sending = grabs.grab(source, release);
  if (sending == null) return;
  ServiceFailure? failure;
  await runAction<void>(
    context,
    action: () async {
      final result = await sending;
      if (result case Err(:final error)) failure = error;
      return result;
    },
    acceptedMessage: strings.grabAccepted(name, title),
    describeFailure: (message) => switch (failure) {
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
    },
    onRefresh: () {},
  );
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
