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
) => sendRequest(
  context,
  ref,
  target,
  name,
  () => target.source.provider.autoSearch(target.media, language),
  queued: true,
  acceptedMessage: BazarrLocalizations.of(context).searchSent(name),
);

Future<void> searchWanted(
  BuildContext context,
  WidgetRef ref,
  MediaKey target,
  String name,
  String title,
  SubtitleLanguage language,
) async {
  final strings = BazarrLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final label = languageLabel(strings, language);
  final requests = ref.read(requestsProvider.notifier);
  final confirming = (target.source.instanceId, target.media);
  if (!requests.beginConfirm(confirming)) return;
  final confirmed = await showConfirmDialog(
    context,
    title: strings.wantedSearchConfirmTitle(label),
    target: strings.wantedBatchLine(title, label),
    consequence: strings.wantedSearchConfirmBody(label, name),
    confirmLabel: strings.wantedSearchConfirmButton,
    destructive: false,
  );
  requests.endConfirm(confirming);
  if (!confirmed) return;
  if (!context.mounted) {
    if (messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text(strings.serviceChanged(name))),
      );
    }
    return;
  }
  await sendRequest(
    context,
    ref,
    target,
    name,
    () => target.source.provider.autoSearch(target.media, language),
    queued: true,
    acceptedMessage: strings.searchSent(name),
    reloadTitle: false,
  );
}

Future<bool> downloadSubtitle(
  BuildContext context,
  WidgetRef ref,
  MediaKey target,
  String name,
  SubtitleCandidate candidate,
) async {
  final strings = BazarrLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final known = switch (ref.read(titleProvider(target))) {
    ViewData(:final value, staleness: null) => value.files.any(
      (file) => sameSubtitleLanguage(file.language, candidate.language),
    ),
    _ => null,
  };
  if (known != false) {
    final language = languageLabel(strings, candidate.language);
    final provider = serverText(candidate.provider) ?? strings.untitled;
    final confirmed = await showConfirmDialog(
      context,
      title: strings.downloadReplaceTitle,
      target: strings.downloadFrom(language, provider),
      consequence: known == null
          ? strings.downloadReplaceUnknown(name, language, provider)
          : strings.downloadReplaceConsequence(name, language, provider),
      confirmLabel: strings.downloadReplaceButton,
    );
    if (!confirmed) return false;
    if (!context.mounted) {
      if (messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(strings.serviceChanged(name))),
        );
      }
      return false;
    }
  }
  return sendRequest(
    context,
    ref,
    target,
    name,
    () => target.source.provider.download(target.media, candidate),
    queued: true,
    acceptedMessage: strings.downloadSent(name),
  );
}

bool sameSubtitleLanguage(SubtitleLanguage a, SubtitleLanguage b) =>
    a.code == b.code && a.forced == b.forced && a.hi == b.hi;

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
  await sendRequest(
    context,
    ref,
    target,
    name,
    write,
    queued: queued,
    acceptedMessage: acceptedMessage,
  );
}

Future<bool> sendRequest(
  BuildContext context,
  WidgetRef ref,
  MediaKey target,
  String name,
  ServiceResult<void> Function() write, {
  required bool queued,
  required String acceptedMessage,
  bool reloadTitle = true,
  VoidCallback? reloadWith,
}) async {
  final strings = BazarrLocalizations.of(context);
  final sending = ref
      .read(requestsProvider.notifier)
      .send(target.source, target.media, write, queued: queued);
  if (sending == null) return false;

  void reload() {
    if (reloadWith != null) {
      if (context.mounted) reloadWith();
      return;
    }
    if (reloadTitle && context.mounted) {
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
