library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/composition.dart';
import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../library_source.dart';
import 'manage_calls.dart';
import 'manage_widgets.dart';

typedef BulkGroup = ({
  LibrarySource source,
  LibraryProvider library,
  List<LibraryItem> items,
});

typedef BulkSendable = ({List<BulkGroup> groups, List<String> unsupported});

Set<ItemRef>? selectionAfterSent(
  Set<ItemRef>? selected,
  Set<ItemRef> accepted,
) {
  final left = {...?selected}..removeAll(accepted);
  return left.isEmpty ? null : left;
}

class BulkEnv {
  BulkEnv(BuildContext context, WidgetRef ref)
    : strings = AppLocalizations.of(context),
      messenger = ScaffoldMessenger.of(context),
      navigator = Navigator.of(context, rootNavigator: true),
      container = ProviderScope.containerOf(context),
      services = ref.read(appServicesProvider);

  final AppLocalizations strings;
  final ScaffoldMessengerState messenger;
  final NavigatorState navigator;
  final ProviderContainer container;
  final AppServices services;
}

BulkSendable collectGroups(
  AppLocalizations strings,
  List<LibrarySource> sources,
  List<LibraryItem> items,
  bool Function(LibraryProvider library) supports,
) {
  final groups = <BulkGroup>[];
  final unsupported = <String>[];
  for (final source in sources) {
    final own = [
      for (final item in items)
        if (item.ref.instanceId == source.id) item,
    ];
    if (own.isEmpty) continue;
    final library = source.active.capability(CapabilityKind.library);
    if (library == null || !supports(library)) {
      unsupported.add(strings.wantedNotSupportedBy(own.length, source.name));
    } else {
      groups.add((source: source, library: library, items: own));
    }
  }
  return (groups: groups, unsupported: unsupported);
}

Future<void> showNothingSent(
  BuildContext context,
  AppLocalizations strings,
  List<String> unsupported,
) async {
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
}

Future<void> sendGroups(
  BulkEnv env,
  BulkSendable sendable, {
  required ServiceResult<void> Function(BulkGroup group) send,
  required String Function(AppLocalizations strings, String name, int count)
  accepted,
  required void Function() onSending,
  required void Function(Set<ItemRef> accepted) onSent,
}) async {
  final strings = env.strings;
  final groups = sendable.groups;
  final unsupported = sendable.unsupported;
  if (groups.every((group) => !group.source.active.isCurrent)) {
    if (env.messenger.mounted) {
      env.messenger.showSnackBar(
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
    final result = await sendOnce(env.services, instance, () => send(group));
    reloadLibrary(env.container, group.library.itemKind, group.source.id);
    results.add(result);
  }
  onSent({
    for (final (index, group) in groups.indexed)
      if (results[index] is Ok)
        for (final item in group.items) item.ref,
  });

  if (results.every((result) => result is Ok)) {
    if (!env.messenger.mounted) return;
    env.messenger.showSnackBar(
      SnackBar(
        content: Text(
          [
            for (final group in groups)
              accepted(strings, group.source.name, group.items.length),
          ].join('\n'),
        ),
      ),
    );
    return;
  }
  if (!env.navigator.mounted) return;
  await showDialog<void>(
    context: env.navigator.context,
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
                  Expanded(child: Text(accepted(strings, name, count))),
                ],
              ),
            );
          case final Err<void, ServiceFailure>? err:
            final error = err?.error;
            if (!single) {
              children.add(
                Semantics(
                  header: true,
                  child: Text(switch (error) {
                    OutcomeUnknown() => strings.bulkUnknownTitle(count),
                    PartlyDeleted(:final deleted, cause: OutcomeUnknown()) =>
                      strings.bulkUnknownTitle(count - deleted),
                    PartlyDeleted() => strings.bulkPartlyDeletedTitle,
                    _ => strings.bulkFailedTitle(count),
                  }, style: Theme.of(context).textTheme.titleSmall),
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
            if (error case PartlyDeleted(:final deleted)) {
              children.add(Text(strings.bulkNotConfirmedDeleted));
              children.add(Text(titles.skip(deleted).join('\n')));
            } else {
              children.add(Text(titles.join('\n')));
            }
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
              : switch (failure?.error) {
                  OutcomeUnknown() => strings.bulkUnknownTitle(
                    groups.single.items.length,
                  ),
                  PartlyDeleted(:final deleted, cause: OutcomeUnknown()) =>
                    strings.bulkUnknownTitle(
                      groups.single.items.length - deleted,
                    ),
                  PartlyDeleted() => strings.bulkPartlyDeletedTitle,
                  _ => strings.bulkFailedTitle(groups.single.items.length),
                },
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
