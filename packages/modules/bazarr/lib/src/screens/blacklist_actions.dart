library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import 'bazarr_source.dart';
import 'labels.dart';
import 'list_controllers.dart';
import 'read_controllers.dart';
import 'requests.dart';
import 'title_actions.dart';

const _blacklistable = {
  SubtitleAction.downloaded,
  SubtitleAction.manuallyDownloaded,
  SubtitleAction.upgraded,
};

const _changesFile = {
  SubtitleAction.deleted,
  SubtitleAction.downloaded,
  SubtitleAction.manuallyDownloaded,
  SubtitleAction.upgraded,
  SubtitleAction.uploaded,
  SubtitleAction.translated,
};

bool canBlacklist(SubtitleHistoryEvent event) =>
    event.blacklistSource?.subsId != null &&
    serverText(event.provider) != null &&
    event.language.code.isNotEmpty &&
    !event.blacklisted &&
    _blacklistable.contains(event.kind);

bool isCurrentSource(
  SubtitleHistoryEvent event,
  List<SubtitleHistoryEvent> newestFirst,
) {
  final source = event.blacklistSource;
  if (source == null) return false;
  final newest = newestFirst
      .where(
        (other) =>
            other.blacklistSource?.path == source.path &&
            _changesFile.contains(other.kind),
      )
      .firstOrNull;
  return newest != null &&
      newest.blacklistSource?.subsId == source.subsId &&
      newest.provider == event.provider;
}

Future<bool?> _stillCurrent(
  BazarrSource source,
  SubtitleHistoryEvent event,
) async {
  final path = event.blacklistSource?.path;
  final title = await source.guard(
    () => source.provider.forMedia(event.mediaRef),
  );
  final history = await source.guard(
    () => source.provider.titleHistory(event.mediaRef),
  );
  return switch ((title, history)) {
    (Ok(value: final title), Ok(value: final history)) =>
      title.files.any((file) => file.path == path) &&
          isCurrentSource(event, history),
    _ => null,
  };
}

Future<void> blacklistSubtitle(
  BuildContext context,
  WidgetRef ref,
  MediaKey target,
  String name,
  SubtitleHistoryEvent event, {
  required VoidCallback reload,
}) async {
  final strings = BazarrLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  void say(String message) {
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  final source = target.source;
  final requests = ref.read(requestsProvider.notifier);
  final confirming = (
    source.instanceId,
    'blacklist',
    event.blacklistSource?.subsId,
    event.blacklistSource?.path,
  );
  if (!canBlacklist(event) || !requests.beginConfirm(confirming)) return;
  try {
    final before = await _stillCurrent(source, event);
    if (!context.mounted) {
      say(strings.serviceChanged(name));
      return;
    }
    if (before == null) {
      say(strings.blacklistNotChecked);
      return;
    }
    if (!before) {
      say(strings.blacklistSourceChanged(name));
      return;
    }
    final language = languageLabel(strings, event.language);
    final provider = serverText(event.provider) ?? strings.untitled;
    final title = serverText(event.title) ?? strings.untitled;
    final confirmed = await showConfirmDialog(
      context,
      title: strings.blacklistAddTitle,
      target: strings.blacklistAddTarget(title, language, provider),
      consequence: strings.blacklistAddConsequence(
        language,
        title,
        provider,
        name,
      ),
      confirmLabel: strings.blacklistAddConfirm,
    );
    if (!confirmed) return;
    if (!context.mounted) {
      say(strings.serviceChanged(name));
      return;
    }
    final after = await _stillCurrent(source, event);
    if (!context.mounted) {
      say(strings.serviceChanged(name));
      return;
    }
    if (after == null) {
      say(strings.blacklistNotChecked);
      return;
    }
    if (!after) {
      say(strings.blacklistSourceChanged(name));
      return;
    }
    final listKey = (
      source: source,
      type: event.mediaRef.kind == SubtitleKind.movie
          ? SubtitleMediaType.movie
          : SubtitleMediaType.episode,
    );
    void reloadAll() {
      reload();
      if (ref.read(blacklistProvider(listKey).exists)) {
        unawaited(ref.read(blacklistProvider(listKey).notifier).reload());
      }
    }

    final sent = await sendRequest(
      context,
      ref,
      target,
      name,
      () => source.provider.addToBlacklist(event),
      queued: false,
      acceptedMessage: strings.blacklistAdded(name),
      reloadWith: reloadAll,
    );
    if (!sent && context.mounted) reloadAll();
  } finally {
    requests.endConfirm(confirming);
  }
}

Future<void> unblacklistSubtitle(
  BuildContext context,
  WidgetRef ref,
  ListKey list,
  String name,
  SubtitleBlacklistEntry entry,
) async {
  final strings = BazarrLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  void say(String message) {
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  final source = list.source;
  final requests = ref.read(requestsProvider.notifier);
  final confirming = (source.instanceId, 'unblacklist', entry.subsId);
  if (!canUnblacklist(entry) || !requests.beginConfirm(confirming)) return;
  try {
    final language = languageLabel(strings, entry.language);
    final provider = serverText(entry.provider) ?? strings.untitled;
    final title = serverText(entry.title) ?? strings.untitled;
    final (sharing, partial) = switch (ref.read(blacklistProvider(list))) {
      ViewData(:final value) => (
        value.items
            .where(
              (listed) =>
                  listed.subsId == entry.subsId &&
                  listed.provider == entry.provider,
            )
            .length,
        value.hasMore,
      ),
      _ => (1, false),
    };
    final confirmed = await showConfirmDialog(
      context,
      title: strings.blacklistRemoveTitle,
      target: strings.blacklistAddTarget(title, language, provider),
      consequence: partial
          ? strings.blacklistRemoveAtLeast(sharing, name)
          : sharing > 1
          ? strings.blacklistRemoveMany(sharing, name)
          : strings.blacklistRemoveConsequence(name),
      confirmLabel: strings.blacklistRemoveConfirm,
      destructive: false,
    );
    if (!confirmed) return;
    if (!context.mounted) {
      say(strings.serviceChanged(name));
      return;
    }
    final stillListed = switch (ref.read(blacklistProvider(list))) {
      ViewData(:final value, staleness: null) => value.items.any(
        (listed) =>
            listed.subsId == entry.subsId && listed.provider == entry.provider,
      ),
      _ => false,
    };
    if (!stillListed) {
      say(strings.blacklistListChanged);
      return;
    }
    await sendRequest(
      context,
      ref,
      (source: source, media: entry.mediaRef),
      name,
      () => source.provider.removeFromBlacklist(entry),
      queued: false,
      acceptedMessage: strings.blacklistRemoved(name),
      reloadWith: () =>
          unawaited(ref.read(blacklistProvider(list).notifier).reload()),
    );
  } finally {
    requests.endConfirm(confirming);
  }
}

bool canUnblacklist(SubtitleBlacklistEntry entry) =>
    entry.subsId != null && serverText(entry.provider) != null;
