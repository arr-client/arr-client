library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import 'labels.dart';
import 'read_controllers.dart';
import 'requests.dart';

Future<void> searchSubtitle(
  BuildContext context,
  WidgetRef ref,
  MediaKey target,
  String name,
  SubtitleLanguage language,
) => _send(
  context,
  ref,
  target,
  name,
  () => target.source.provider.autoSearch(target.media, language),
  queued: true,
  acceptedMessage: BazarrLocalizations.of(context).searchSent(name),
);

Future<bool> downloadSubtitle(
  BuildContext context,
  WidgetRef ref,
  MediaKey target,
  String name,
  SubtitleCandidate candidate,
) => _send(
  context,
  ref,
  target,
  name,
  () => target.source.provider.download(target.media, candidate),
  queued: true,
  acceptedMessage: BazarrLocalizations.of(context).downloadSent(name),
);

Future<void> deleteSubtitle(
  BuildContext context,
  WidgetRef ref,
  MediaKey target,
  String name,
  SubtitleFile file,
) {
  final strings = BazarrLocalizations.of(context);
  return _confirmed(
    context,
    ref,
    target,
    name,
    file,
    title: strings.deleteTitle,
    consequence: strings.deleteConsequence(
      languageLabel(strings, file.language),
      name,
    ),
    confirmLabel: strings.deleteButton,
    destructive: true,
    write: () => target.source.provider.delete(file),
    queued: false,
    acceptedMessage: strings.deleted(name),
  );
}

Future<void> syncSubtitle(
  BuildContext context,
  WidgetRef ref,
  MediaKey target,
  String name,
  SubtitleFile file,
) {
  final strings = BazarrLocalizations.of(context);
  return _confirmed(
    context,
    ref,
    target,
    name,
    file,
    title: strings.syncTitle,
    consequence: strings.syncConsequence(name),
    confirmLabel: strings.syncButton,
    destructive: false,
    write: () => target.source.provider.sync(file),
    queued: true,
    acceptedMessage: strings.syncSent(name),
  );
}

Future<void> _confirmed(
  BuildContext context,
  WidgetRef ref,
  MediaKey target,
  String name,
  SubtitleFile file, {
  required String title,
  required String consequence,
  required String confirmLabel,
  required bool destructive,
  required ServiceResult<void> Function() write,
  required bool queued,
  required String acceptedMessage,
}) async {
  final strings = BazarrLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  void say(String message) {
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  final confirmed = await showConfirmDialog(
    context,
    title: title,
    target: pathText(file.path),
    consequence: consequence,
    confirmLabel: confirmLabel,
    destructive: destructive,
  );
  if (!confirmed) return;
  if (!context.mounted) {
    say(strings.serviceChanged(name));
    return;
  }

  final stillListed = switch (ref.read(titleProvider(target))) {
    ViewData(:final value, staleness: null) => value.files.any(
      (now) => now.path == file.path,
    ),
    _ => false,
  };
  if (!stillListed) {
    say(strings.fileChanged);
    return;
  }
  await _send(
    context,
    ref,
    target,
    name,
    write,
    queued: queued,
    acceptedMessage: acceptedMessage,
  );
}

Future<bool> _send(
  BuildContext context,
  WidgetRef ref,
  MediaKey target,
  String name,
  ServiceResult<void> Function() write, {
  required bool queued,
  required String acceptedMessage,
}) async {
  final strings = BazarrLocalizations.of(context);
  final sending = ref
      .read(requestsProvider.notifier)
      .send(target.source, target.media, write, queued: queued);
  if (sending == null) return false;

  void reload() {
    if (context.mounted) {
      unawaited(ref.read(titleProvider(target).notifier).reload());
    }
  }

  ServiceFailure? failure;
  final result = await runAction<void>(
    context,
    action: () async {
      final result = await sending;
      if (result case Err(:final error)) failure = error;
      return result;
    },
    acceptedMessage: acceptedMessage,
    describeFailure: (message) => switch (failure) {
      OutcomeUnknown() => strings.outcomeUnknown(name),
      Validation() => strings.refused(name),
      _ => message,
    },
    onRefresh: reload,
    onGone: reload,
  );
  if (!queued && result is Ok) reload();
  return switch (result) {
    Ok() || Err(error: OutcomeUnknown()) => true,
    Err() => false,
  };
}
