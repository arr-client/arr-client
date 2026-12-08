library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'status_data.dart';
import 'status_row.dart';
import 'status_section.dart';

class RootsBlock extends ConsumerWidget {
  const RootsBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return StatusSection<RootFolder>(
      title: strings.sysRootsHeading,
      answers: ref.watch(statusRootsProvider(instanceId)),
      onRetry: () => unawaited(
        ref.read(statusRootsProvider(instanceId).notifier).reload(),
      ),
      body: (context, value) => value.isEmpty
          ? Text(strings.sysNoRoots)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final root in value) RootRow(root: root)],
            ),
    );
  }
}

class RootRow extends StatelessWidget {
  const RootRow({required this.root, super.key});

  final RootFolder root;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final tones = ServiceStatusColors.of(context);
    final (tone, icon, word) = root.accessible
        ? (
            tones.connected,
            Icons.check_circle_outline,
            strings.sysRootAccessible,
          )
        : (tones.problem, Icons.error_outline, strings.sysRootNotAccessible);
    final free = switch (root.freeSpace) {
      final bytes? => strings.sysRootFree(formatBytes(context, bytes)),
      null => strings.sysRootFreeUnknown,
    };
    final unmapped = switch (root.unmappedCount) {
      final count? => strings.sysRootUnmapped(count),
      null => null,
    };
    return StatusRow(
      colors: serviceColors(tone),
      icon: icon,
      word: word,
      title: root.path,
      lines: [free, ?unmapped],
      sentence: [word, root.path, free, ?unmapped].join('. '),
    );
  }
}
