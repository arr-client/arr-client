library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../artwork/row_thumbnail.dart';
import '../discover/discover_quick_sheet.dart';
import 'merge.dart';
import 'not_in_library_data.dart';

String notInLibraryKind(AppLocalizations strings, DiscoveryTitle title) =>
    title.mediaType == DiscoveryMediaType.movie
    ? strings.calendarNotInLibraryMovie
    : strings.calendarNotInLibrarySeries;

Future<void> openNotInLibrary(
  BuildContext context,
  WidgetRef ref,
  UnlistedRelease release,
) async {
  final discovery = ref
      .read(scopeProvider)
      ?.instance(release.instanceId)
      ?.capability(CapabilityKind.discovery);
  if (discovery == null) return;
  await context.push<void>(discovery.detailRoute(release.title).location);
  if (context.mounted) {
    unawaited(
      ref
          .read(notInLibraryProvider.notifier)
          .reload(instanceId: release.instanceId),
    );
  }
}

Future<void> quickNotInLibrary(
  BuildContext context,
  WidgetRef ref,
  UnlistedRelease release,
) async {
  final reason = AppLocalizations.of(context).calendarNotInLibrary;
  final active = ref.read(scopeProvider)?.instance(release.instanceId);
  if (active == null) return;
  final requests = active.capability(CapabilityKind.request);
  final choice = await showDiscoverQuickSheet(
    context,
    title: release.title,
    instanceId: release.instanceId,
    artwork: active.context.artwork,
    reason: reason,
    canRequest: requests != null,
  );
  if (!context.mounted) return;
  switch (choice) {
    case QuickChoice.open:
      await openNotInLibrary(context, ref, release);
    case QuickChoice.request when requests != null:
      await context.push<void>(
        requests.requestRoute(release.title, is4k: false).location,
      );
      if (context.mounted) {
        unawaited(
          ref
              .read(notInLibraryProvider.notifier)
              .reload(instanceId: release.instanceId),
        );
      }
    case _:
  }
}

RowAction notInLibraryAction(
  BuildContext context,
  WidgetRef ref,
  UnlistedRelease release,
) {
  final strings = AppLocalizations.of(context);
  return RowAction(
    icon: Icons.add_circle_outline,
    label: strings.calendarNotInLibraryQuickShort,
    spoken: strings.calendarNotInLibraryQuick(release.title.title),
    onInvoke: () => unawaited(quickNotInLibrary(context, ref, release)),
  );
}

class NotInLibraryTile extends ConsumerWidget {
  const NotInLibraryTile({
    required this.release,
    required this.showService,
    this.swipe = false,
    super.key,
  });

  final UnlistedRelease release;

  final bool showService;

  final bool swipe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final title = release.title;
    final action = notInLibraryAction(context, ref, release);
    final tile = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outline, width: 1.5),
          borderRadius: BorderRadius.circular(8),
        ),
        child: ListTile(
          leading: PosterThumbnail(
            instanceId: release.instanceId,
            kind: title.mediaType == DiscoveryMediaType.movie
                ? MediaKind.movie
                : MediaKind.series,
            images: [?title.poster],
            title: title.title,
          ),
          title: Text(title.title),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.add_circle_outline,
                      size: scaler.scale(16),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      strings.calendarNotInLibrary,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                ],
              ),
              Text(
                [
                  notInLibraryKind(strings, title),
                  strings.calendarNotInLibraryDate(release.service),
                ].join(' · '),
              ),
            ],
          ),
          onTap: () => unawaited(openNotInLibrary(context, ref, release)),
          onLongPress: action.onInvoke,
        ),
      ),
    );
    return Semantics(
      customSemanticsActions: rowSemanticsActions([action]),
      onLongPressHint: action.spoken,
      child: swipe
          ? SwipeActions(
              dismissKey: ValueKey((
                release.instanceId,
                title.mediaType,
                title.tmdbId,
              )),
              start: action,
              child: tile,
            )
          : tile,
    );
  }
}

class NotInLibraryCell extends ConsumerWidget {
  const NotInLibraryCell({required this.release, super.key});

  final UnlistedRelease release;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final title = release.title;
    final action = notInLibraryAction(context, ref, release);
    void open() => unawaited(openNotInLibrary(context, ref, release));
    return Semantics(
      button: true,
      customSemanticsActions: rowSemanticsActions([action]),
      onLongPressHint: action.spoken,
      label: strings.calendarNotInLibraryLabel(
        title.title,
        notInLibraryKind(strings, title),
      ),
      excludeSemantics: true,
      onTap: open,
      onLongPress: action.onInvoke,
      child: InkWell(
        onTap: open,
        onLongPress: action.onInvoke,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  color: theme.colorScheme.outline,
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title.title, style: theme.textTheme.bodySmall),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.add_circle_outline,
                            size: scaler.scale(12),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            strings.calendarNotInLibrary,
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
