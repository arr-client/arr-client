library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../wanted/wanted_search.dart';
import 'calendar_data.dart';

enum _Choice { search, interactive }

class ReleaseSearch {
  const ReleaseSearch._({
    required this.onLongPress,
    required this.actions,
    this.onSearch,
  });

  static const none = ReleaseSearch._(onLongPress: null, actions: {});

  final VoidCallback? onLongPress;

  final VoidCallback? onSearch;

  final Map<CustomSemanticsAction, VoidCallback> actions;

  bool get offered => onLongPress != null;

  static ReleaseSearch of(
    BuildContext context,
    WidgetRef ref,
    CalendarEvent event,
    DateTime now,
  ) {
    final missing = event.slot == null
        ? event.state == ItemState.missing
        : event.status(now) == CalendarStatus.missing;
    if (!missing) return none;
    final instance = ref
        .watch(scopeProvider)
        ?.instance(event.itemRef.instanceId);
    final target = MediaTarget(event.itemRef);
    final commands = instance?.capability(CapabilityKind.command);
    if (instance == null ||
        commands == null ||
        !commands.supports(CommandAction.search, target)) {
      return none;
    }
    final sending = ref
        .watch(wantedSearchesProvider)
        .contains(instance.instance.id);
    if (sending) return none;
    final strings = AppLocalizations.of(context);
    void search() => unawaited(_search(context, ref, instance, event));
    void interactive() =>
        unawaited(context.push<void>(releasesLocation(target)));
    return ReleaseSearch._(
      onSearch: search,
      onLongPress: () => unawaited(
        _menu(context, event, search: search, interactive: interactive),
      ),
      actions: {
        CustomSemanticsAction(label: strings.wantedSearchItem(event.title)):
            search,
        CustomSemanticsAction(
          label: strings.calendarInteractiveSearchItem(event.title),
        ): interactive,
      },
    );
  }
}

Future<void> _menu(
  BuildContext context,
  CalendarEvent event, {
  required VoidCallback search,
  required VoidCallback interactive,
}) async {
  final strings = AppLocalizations.of(context);
  final ui = UiLocalizations.of(context);
  final choice = await showModalBottomSheet<_Choice>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Semantics(
                header: true,
                child: Text(
                  event.title,
                  style: Theme.of(sheet).textTheme.titleMedium,
                ),
              ),
            ),
            ListTile(
              minTileHeight: 48,
              leading: const Icon(Icons.search),
              title: Text(ui.rowActionSearch),
              onTap: () => Navigator.pop(sheet, _Choice.search),
            ),
            ListTile(
              minTileHeight: 48,
              leading: const Icon(Icons.manage_search),
              title: Text(strings.calendarInteractiveSearch),
              onTap: () => Navigator.pop(sheet, _Choice.interactive),
            ),
          ],
        ),
      ),
    ),
  );
  switch (choice) {
    case _Choice.search:
      search();
    case _Choice.interactive:
      interactive();
    case null:
      break;
  }
}

Future<void> _search(
  BuildContext context,
  WidgetRef ref,
  ActiveInstance instance,
  CalendarEvent event,
) async {
  if (!instance.isCurrent) return;
  final strings = AppLocalizations.of(context);
  final name = instance.instance.name;
  final sent = ref.read(wantedSearchesProvider.notifier).sendTargets(instance, [
    MediaTarget(event.itemRef),
  ]);
  if (sent == null) return;
  final refresh = ref.read(calendarRefreshProvider.notifier);
  final result = await runAction<Command>(
    context,
    action: () => sent,
    acceptedMessage: strings.wantedSearchAcceptedOne(name, event.title),
    describeFailure: (message) => strings.wantedSearchFailed(name, message),
    onRefresh: refresh.request,
    onGone: refresh.request,
  );
  if (result is Ok) refresh.request();
}
