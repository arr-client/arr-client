library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'wanted_search.dart' show SearchBatch;

WantedControls? wantedControls(ActiveInstance instance) =>
    switch (instance.capability(CapabilityKind.wanted)) {
      final WantedControls controls => controls,
      _ => null,
    };

bool canMonitor(WantedControls? controls, LibraryItem item) =>
    controls != null && controls.monitorable.contains(item.ref.kind);

List<SearchBatch> monitorable(List<SearchBatch> batches) => [
  for (final (:instance, :items) in batches)
    if (wantedControls(instance) case final controls?)
      (
        instance: instance,
        items: [
          for (final item in items)
            if (canMonitor(controls, item)) item,
        ],
      ),
];

List<SearchBatch> notMonitorable(List<SearchBatch> batches) => [
  for (final (:instance, :items) in batches)
    if ([
          for (final item in items)
            if (!canMonitor(wantedControls(instance), item)) item,
        ]
        case final left when left.isNotEmpty)
      (instance: instance, items: left),
];

String wantedNoun(
  AppLocalizations strings,
  Iterable<LibraryItem> items,
  int count,
) {
  final kinds = {for (final item in items) item.ref.kind};
  return wantedNounOf(strings, kinds.singleOrNull, count);
}

String wantedNounOf(AppLocalizations strings, MediaKind? kind, int count) {
  return switch (kind) {
    MediaKind.episode => strings.wantedNounEpisode(count),
    MediaKind.movie => strings.wantedNounMovie(count),
    MediaKind.album => strings.wantedNounAlbum(count),
    MediaKind.book => strings.wantedNounBook(count),
    _ => strings.wantedNounItem(count),
  };
}

Future<void> monitorWanted(
  BuildContext context,
  WidgetRef ref,
  List<SearchBatch> batches, {
  required bool monitored,
  required void Function(String instanceId) onRefresh,
  void Function(Set<ItemRef> sent)? onSent,
}) async {
  final strings = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final log = ref.read(appServicesProvider).log;
  final asked = [
    for (final batch in monitorable(batches))
      if (batch.items.isNotEmpty) batch,
  ];
  final count = asked.fold<int>(0, (sum, batch) => sum + batch.items.length);
  final unsupported = [
    for (final (:instance, :items) in notMonitorable(batches))
      strings.wantedNotSupportedBy(items.length, instance.instance.name),
  ];
  final everything = [for (final batch in asked) ...batch.items];
  final noun = wantedNoun(strings, everything, count);
  final nouns = wantedNoun(strings, everything, 2);
  if (count == 0) {
    if (unsupported.isEmpty || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(strings.wantedNothingSentTitle),
        content: Text(unsupported.join('\n')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).closeButtonLabel),
          ),
        ],
      ),
    );
    return;
  }

  final confirmed = await showConfirmDialog(
    context,
    title: monitored
        ? strings.wantedMonitorTitle(count, noun)
        : strings.wantedUnmonitorTitle(count, noun),
    target: [
      for (final (:instance, :items) in asked)
        strings.wantedItemsOn(items.length, instance.instance.name),
      ...unsupported,
    ].join('\n'),
    consequence: monitored
        ? strings.wantedMonitorConsequence(nouns)
        : strings.wantedUnmonitorConsequence(nouns),
    confirmLabel: monitored
        ? strings.wantedMonitorConfirm(count, noun)
        : strings.wantedUnmonitorConfirm(count, noun),
    destructive: false,
  );
  if (!confirmed || !context.mounted) return;
  final answers = <(SearchBatch, Result<void, ServiceFailure>?)>[];
  String done(SearchBatch batch) {
    final name = batch.instance.instance.name;
    final size = batch.items.length;
    final kind = wantedNoun(strings, batch.items, size);
    return monitored
        ? strings.wantedMonitorDone(name, size, kind)
        : strings.wantedUnmonitorDone(name, size, kind);
  }

  String line(SearchBatch batch, Result<void, ServiceFailure>? result) {
    final name = batch.instance.instance.name;
    return switch (result) {
      null => strings.releaseServiceChanged(name),
      Ok() => done(batch),
      Err(error: NotFound()) => strings.wantedMonitorFailed(
        name,
        UiLocalizations.of(messenger.context).itemGone,
      ),
      Err(:final error) => strings.wantedMonitorFailed(
        name,
        failureMessage(messenger.context, error),
      ),
    };
  }

  await runAction<void>(
    context,
    action: () async {
      for (final batch in asked) {
        final controls = wantedControls(batch.instance);
        if (!batch.instance.isCurrent || controls == null) {
          answers.add((batch, null));
          continue;
        }
        try {
          answers.add((
            batch,
            await controls.setMonitored([
              for (final item in batch.items) item.ref,
            ], monitored),
          ));
        } catch (error) {
          log.log(LogLevel.error, 'Monitoring failed (${error.runtimeType})');
          answers.add((batch, const Err(OutcomeUnknown())));
        }
      }
      return answers.every((answer) => answer.$2 is Ok)
          ? const Ok(null)
          : const Err(Conflict());
    },
    acceptedMessage: [for (final batch in asked) done(batch)].join('\n'),
    describeFailure: (_) =>
        [for (final (batch, result) in answers) line(batch, result)].join('\n'),
    onRefresh: () {},
  );
  onSent?.call({
    for (final (batch, result) in answers)
      if (result != null)
        for (final item in batch.items) item.ref,
  });
  for (final (batch, result) in answers) {
    final changed = switch (result) {
      Ok() || Err(error: OutcomeUnknown() || NotFound()) => true,
      _ => false,
    };
    if (changed) onRefresh(batch.instance.instance.id);
  }
}
