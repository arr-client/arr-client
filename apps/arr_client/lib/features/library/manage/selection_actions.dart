library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../library_source.dart';
import 'bulk_edit_sheet.dart';
import 'manage_calls.dart';
import 'manage_widgets.dart';
import 'search_tasks.dart';

typedef _Group = ({
  LibrarySource source,
  LibraryProvider library,
  List<LibraryItem> items,
});

Future<void> editSelection(
  BuildContext context,
  WidgetRef ref,
  List<LibrarySource> sources,
  List<LibraryItem> items, {
  required VoidCallback onSending,
  required void Function(Set<ItemRef> accepted) onSent,
}) async {
  final strings = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final container = ProviderScope.containerOf(context);
  final services = ref.read(appServicesProvider);

  final groups = <_Group>[];
  final unsupported = <String>[];
  for (final source in sources) {
    final own = [
      for (final item in items)
        if (item.ref.instanceId == source.id) item,
    ];
    if (own.isEmpty) continue;
    final library = source.active.capability(CapabilityKind.library);
    if (library == null) {
      unsupported.add(strings.wantedNotSupportedBy(own.length, source.name));
    } else {
      groups.add((source: source, library: library, items: own));
    }
  }
  if (groups.isEmpty) {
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

  final changes = await showBulkEditSheet(
    context,
    services: [
      for (final group in groups)
        (
          name: group.source.name,
          titles: [for (final item in group.items) itemName(item)],
        ),
    ],
    notSent: unsupported,
    options: groups.length == 1 ? groups.single.source.options : null,
    series: groups.every(
      (group) => group.items.every((item) => item is Series),
    ),
  );
  if (changes == null) return;
  if (groups.every((group) => !group.source.active.isCurrent)) {
    if (messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            strings.titleProblem(
              groups.map((group) => group.source.name).join(', '),
              strings.bulkNotSent,
            ),
          ),
        ),
      );
    }
    return;
  }
  onSending();
  final results = <Result<void, ServiceFailure>?>[];
  for (final group in groups) {
    final instance = group.source.active;
    if (!instance.isCurrent) {
      results.add(null);
      continue;
    }
    final result = await sendOnce(
      services,
      instance,
      () => group.library.bulkEdit([
        for (final item in group.items) item.ref,
      ], changes),
    );
    reloadLibrary(container, group.library.itemKind, group.source.id);
    results.add(result);
  }
  onSent({
    for (final (index, group) in groups.indexed)
      if (results[index] is Ok)
        for (final item in group.items) item.ref,
  });

  if (results.every((result) => result is Ok)) {
    if (!messenger.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          [
            for (final group in groups)
              strings.bulkAccepted(group.source.name, group.items.length),
          ].join('\n'),
        ),
      ),
    );
    return;
  }
  if (!navigator.mounted) return;
  await showDialog<void>(
    context: navigator.context,
    builder: (context) {
      final single = groups.length == 1;
      final children = <Widget>[];
      for (final (index, group) in groups.indexed) {
        final name = group.source.name;
        final count = group.items.length;
        final titles = [for (final item in group.items) itemName(item)];
        if (children.isNotEmpty) children.add(const SizedBox(height: 16));
        switch (results[index]) {
          case Ok():
            children.add(
              Row(
                children: [
                  const ExcludeSemantics(
                    child: Icon(Icons.check_circle_outline),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(strings.bulkAccepted(name, count))),
                ],
              ),
            );
          case final Err<void, ServiceFailure>? err:
            final error = err?.error;
            if (!single) {
              children.add(
                Semantics(
                  header: true,
                  child: Text(
                    error is OutcomeUnknown
                        ? strings.bulkUnknownTitle(count)
                        : strings.bulkFailedTitle(count),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              );
            }
            children.add(
              Problem(
                strings.titleProblem(
                  name,
                  error == null
                      ? strings.bulkNotSent
                      : failureMessage(context, error),
                ),
              ),
            );
            children.add(const SizedBox(height: 8));
            children.add(Text(titles.join('\n')));
        }
      }
      for (final line in unsupported) {
        children.add(const SizedBox(height: 16));
        children.add(Text(line));
      }
      final failure = results
          .whereType<Err<void, ServiceFailure>>()
          .firstOrNull;
      return AlertDialog(
        scrollable: true,
        title: Text(
          !single
              ? strings.bulkMixedTitle
              : failure?.error is OutcomeUnknown
              ? strings.bulkUnknownTitle(groups.single.items.length)
              : strings.bulkFailedTitle(groups.single.items.length),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).closeButtonLabel),
          ),
        ],
      );
    },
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
