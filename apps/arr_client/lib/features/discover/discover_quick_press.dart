library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'discover_quick_sheet.dart';

typedef QuickPress = ({VoidCallback onLongPress, String longPressLabel});

QuickPress discoverQuickPress(
  BuildContext context,
  WidgetRef ref, {
  required String instanceId,
  required DiscoveryTitle title,
  required ArtworkLoader? artwork,
  required String? reason,
  required Future<void> Function() onOpen,
  required VoidCallback onRequested,
  bool isStale = false,
  PosterChip? held,
  bool stateKnown = true,
}) {
  final strings = AppLocalizations.of(context);
  final requests = ref
      .read(scopeProvider)
      ?.instance(instanceId)
      ?.capability(CapabilityKind.request);
  final asks = quickAsks(
    title: title,
    canRequest: requests != null,
    isStale: isStale,
    held: held != null,
  );

  Future<void> show() async {
    final choice = await showDiscoverQuickSheet(
      context,
      title: title,
      instanceId: instanceId,
      artwork: artwork,
      reason: reason,
      canRequest: requests != null,
      isStale: isStale,
      held: held,
      stateKnown: stateKnown,
    );
    if (!context.mounted) return;
    switch (choice) {
      case QuickChoice.open:
        await onOpen();
      case QuickChoice.request when requests != null && asks:
        await context.push<void>(
          requests.requestRoute(title, is4k: false).location,
        );
        if (context.mounted) onRequested();
      case _:
    }
  }

  return (
    onLongPress: () => unawaited(show()),
    longPressLabel: asks
        ? strings.discoverQuickActionRequest
        : strings.discoverQuickActionLook,
  );
}
