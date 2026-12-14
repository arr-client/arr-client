library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../library_source.dart';
import 'bulk_dispatch.dart';
import 'bulk_edit_sheet.dart';
import 'bulk_series_sheets.dart';
import 'manage_calls.dart';
import 'manage_widgets.dart';
import 'search_tasks.dart';

Future<void> editSelection(
  BuildContext context,
  WidgetRef ref,
  List<LibrarySource> sources,
  List<LibraryItem> items, {
  required VoidCallback onSending,
  required void Function(Set<ItemRef> accepted) onSent,
}) async {
  final env = BulkEnv(context, ref);
  final sendable = collectGroups(env.strings, sources, items, (_) => true);
  final groups = sendable.groups;
  if (groups.isEmpty) {
    await showNothingSent(context, env.strings, sendable.unsupported);
    return;
  }

  final changes = await showBulkEditSheet(
    context,
    services: [
      for (final group in groups)
        (
          name: group.source.name,
          titles: [for (final item in group.items) itemName(item)],
        ),
    ],
    notSent: sendable.unsupported,
    options: groups.length == 1 ? groups.single.source.options : null,
    series: groups.every(
      (group) => group.items.every((item) => item is Series),
    ),
    authors: _authorsOnly(groups),
  );
  if (changes == null) return;
  await sendGroups(
    env,
    sendable,
    send: (group) => group.library.bulkEdit([
      for (final item in group.items) item.ref,
    ], changes),
    accepted: (strings, name, count) => strings.bulkAccepted(name, count),
    onSending: onSending,
    onSent: onSent,
  );
}

Future<void> searchSelection(
  BuildContext context,
  WidgetRef ref,
  ActiveInstance instance,
  List<LibraryItem> items, {
  required VoidCallback onStarted,
}) async {
  final commands = instance.capability(CapabilityKind.command);
  final own = [
    for (final item in items)
      if (item.ref.instanceId == instance.instance.id &&
          (commands?.supports(CommandAction.search, MediaTarget(item.ref)) ??
              false))
        item,
  ];
  if (commands == null || own.isEmpty) return;
  final strings = AppLocalizations.of(context);
  final tasks = ref.read(searchTasksProvider.notifier);
  final titles = [for (final item in own) itemName(item)];
  final confirmed = await showConfirmDialog(
    context,
    title: strings.bulkSearchConfirmTitle(own.length),
    target: own.length == 1
        ? titles.single
        : strings.bulkListed(own.length, instance.instance.name),
    consequence: strings.bulkSearchConsequence(instance.instance.name),
    options: own.length == 1 ? null : Text(titles.join('\n')),
    confirmLabel: strings.bulkSearchConfirm(own.length),
    destructive: false,
  );
  if (!confirmed) return;
  onStarted();
  unawaited(
    tasks.start(instance, commands, [
      for (final item in own) (item: item.ref, title: itemName(item)),
    ]),
  );
}

BulkSendable _bulkGroups(
  AppLocalizations strings,
  List<LibrarySource> sources,
  List<LibraryItem> items,
) =>
    collectGroups(strings, sources, items, (library) => library is LibraryBulk);

LibraryBulk _bulk(BulkGroup group) => group.library as LibraryBulk;

bool _seriesOnly(List<BulkGroup> groups) =>
    groups.every((group) => group.items.every((item) => item is Series));

bool _authorsOnly(List<BulkGroup> groups) =>
    groups.every((group) => group.items.every((item) => item is Author));

int _unmonitoredMonitoredBy(List<BulkGroup> groups, String optionId) => [
  for (final group in groups)
    if (_bulk(group).bulkMonitorOptions
        .any((option) => option.id == optionId && option.alsoMonitorsItem))
      for (final item in group.items)
        if (!item.monitored) item,
].length;

List<ItemRef> _refs(BulkGroup group) => [
  for (final item in group.items) item.ref,
];

List<BulkService> _services(List<BulkGroup> groups) => [
  for (final group in groups)
    (
      name: group.source.name,
      titles: [for (final item in group.items) itemName(item)],
    ),
];

Future<void> monitorSelection(
  BuildContext context,
  WidgetRef ref,
  List<LibrarySource> sources,
  List<LibraryItem> items, {
  required VoidCallback onSending,
  required void Function(Set<ItemRef> accepted) onSent,
}) async {
  final env = BulkEnv(context, ref);
  final sendable = _bulkGroups(env.strings, sources, items);
  final groups = sendable.groups;
  if (groups.isEmpty) {
    await showNothingSent(context, env.strings, sendable.unsupported);
    return;
  }
  final shared = [
    for (final option in _bulk(groups.first).bulkMonitorOptions)
      if (groups.every(
        (group) =>
            _bulk(group).bulkMonitorOptions
                .any((other) => other.id == option.id),
      ))
        option,
  ];
  final option = await showMonitoringSheet(
    context,
    services: _services(groups),
    options: shared,
    seriesOnly: _seriesOnly(groups),
    authorsOnly: _authorsOnly(groups),
    notSent: sendable.unsupported,
    alsoMonitors: {
      for (final option in shared)
        option.id: _unmonitoredMonitoredBy(groups, option.id),
    },
  );
  if (option == null) return;
  await sendGroups(
    env,
    sendable,
    send: (group) => _bulk(group).bulkMonitoring(_refs(group), option),
    accepted: (strings, name, count) =>
        strings.bulkMonitoringAccepted(name, count),
    onSending: onSending,
    onSent: onSent,
  );
}

Future<BulkSendable> _renameable(
  BuildContext context,
  BulkEnv env,
  BulkSendable sendable,
) async {
  final answers = await Future.wait([
    for (final group in sendable.groups)
      switch (group.library) {
        final RenameGated gated when group.source.active.isCurrent => readOf(
          env.services,
          gated.renamingAllowed,
        ),
        _ => Future.value(const Ok<void, ServiceFailure>(null)),
      },
  ]);
  final groups = <BulkGroup>[];
  final notSent = [...sendable.unsupported];
  for (final (index, group) in sendable.groups.indexed) {
    switch (answers[index]) {
      case Ok():
        groups.add(group);
      case Err(:final error):
        if (!context.mounted) continue;
        notSent.add(
          env.strings.titleProblem(
            group.source.name,
            failureMessage(context, error),
          ),
        );
    }
  }
  return (groups: groups, unsupported: notSent);
}

Future<void> renameSelection(
  BuildContext context,
  WidgetRef ref,
  List<LibrarySource> sources,
  List<LibraryItem> items, {
  required bool Function() stillWanted,
  required VoidCallback onSending,
  required void Function(Set<ItemRef> accepted) onSent,
}) async {
  final env = BulkEnv(context, ref);
  final strings = env.strings;
  var sendable = _bulkGroups(strings, sources, items);
  if (sendable.groups.any((group) => group.library is RenameGated)) {
    onSending();
    sendable = await _renameable(context, env, sendable);
    final wanted = stillWanted();
    onSent(const {});
    if (!wanted || !context.mounted) return;
  }
  final groups = sendable.groups;
  if (groups.isEmpty) {
    await showNothingSent(context, strings, sendable.unsupported);
    return;
  }
  final count = groups.fold<int>(0, (sum, group) => sum + group.items.length);
  final titles = [
    for (final group in groups)
      for (final item in group.items) itemName(item),
  ];
  final confirmed = await showConfirmDialog(
    context,
    title: strings.bulkRenameConfirmTitle(count),
    target: [
      for (final group in groups)
        strings.bulkListed(group.items.length, group.source.name),
      ...sendable.unsupported,
    ].join('\n'),
    consequence: switch (groups.map((group) => group.source.name).join(', ')) {
      final names when _seriesOnly(groups) => strings.bulkRenameConsequence(
        names,
      ),
      final names when _authorsOnly(groups) =>
        strings.bulkRenameConsequenceAuthors(names),
      final names => strings.bulkRenameConsequenceTitles(names),
    },
    options: count == 1 ? null : Text(titles.join('\n')),
    confirmLabel: strings.bulkRenameConfirm(count),
    destructive: false,
  );
  if (!confirmed) return;
  await sendGroups(
    env,
    sendable,
    send: (group) => _bulk(group).bulkRename(_refs(group)),
    accepted: (strings, name, count) => strings.bulkRenameAccepted(name, count),
    onSending: onSending,
    onSent: onSent,
  );
}

Future<void> deleteSelection(
  BuildContext context,
  WidgetRef ref,
  List<LibrarySource> sources,
  List<LibraryItem> items, {
  required VoidCallback onSending,
  required void Function(Set<ItemRef> accepted) onSent,
}) async {
  final env = BulkEnv(context, ref);
  final sendable = _bulkGroups(env.strings, sources, items);
  final groups = sendable.groups;
  if (groups.isEmpty) {
    await showNothingSent(context, env.strings, sendable.unsupported);
    return;
  }
  var files = 0;
  var bytes = 0;
  for (final group in groups) {
    for (final item in group.items) {
      bytes += item.sizeOnDisk;
      switch (item) {
        case Series():
          files += item.episodeFileCount;
        case Movie(hasFile: true):
          files += 1;
        case Artist():
          files += item.trackFileCount;
        case Author():
          files += item.bookFileCount;
        default:
      }
    }
  }
  final choice = await showBulkDeleteDialog(
    context,
    services: _services(groups),
    files: files,
    bytes: bytes,
    seriesOnly: _seriesOnly(groups),
    notSent: sendable.unsupported,
  );
  if (choice == null) return;
  await sendGroups(
    env,
    sendable,
    send: (group) => _bulk(group).bulkDelete(
      _refs(group),
      deleteFiles: choice.deleteFiles,
      addImportExclusion: choice.addImportExclusion,
    ),
    accepted: (strings, name, count) => strings.bulkDeleteAccepted(name, count),
    onSending: onSending,
    onSent: onSent,
  );
}
