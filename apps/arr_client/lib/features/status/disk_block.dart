library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'status_data.dart';
import 'status_logic.dart';
import 'status_row.dart';
import 'status_section.dart';

class DiskBlock extends ConsumerWidget {
  const DiskBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return StatusSection<DiskSpace>(
      title: strings.sysDiskHeading,
      answers: ref.watch(statusDiskProvider(instanceId)),
      onRetry: () =>
          unawaited(ref.read(statusDiskProvider(instanceId).notifier).reload()),
      body: (context, value) => value.isEmpty
          ? Text(strings.homeNoDisks)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final disk in value) DiskRow(disk: disk)],
            ),
    );
  }
}

class DiskRow extends StatelessWidget {
  const DiskRow({required this.disk, super.key});

  final DiskSpace disk;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final tones = ServiceStatusColors.of(context);
    final level = diskLevel(disk);
    final (tone, icon, word) = switch (level) {
      DiskLevel.ok => (
        tones.connected,
        Icons.check_circle_outline,
        strings.sysDiskOk,
      ),
      DiskLevel.warning => (
        tones.warning,
        Icons.warning_amber_outlined,
        strings.sysDiskWarning,
      ),
      DiskLevel.danger => (
        tones.problem,
        Icons.error_outline,
        strings.sysDiskDanger,
      ),
      DiskLevel.unknown => (
        tones.neutral,
        Icons.help_outline,
        strings.sysDiskNoTotal,
      ),
    };
    final percent = diskUsedPercent(disk);
    final free = formatBytes(context, disk.free);
    final space = disk.total > 0
        ? strings.homeDiskFreeOf(free, formatBytes(context, disk.total))
        : strings.homeDiskFree(free);
    final used = percent == null ? null : strings.sysDiskPercentUsed(percent);
    return StatusRow(
      colors: serviceColors(tone),
      icon: icon,
      word: word,
      title: disk.path,
      lines: [space, ?used],
      bar: diskUsedFraction(disk),
      barLabel: strings.homeDiskUsed,
      barValue: used,
      sentence: [word, disk.path, space, ?used].join('. '),
    );
  }
}
