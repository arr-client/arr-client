library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/today.dart';
import 'status_data.dart';
import 'status_logic.dart';
import 'status_row.dart';
import 'status_section.dart';
import 'status_text.dart';
import 'system_page.dart';
import 'tasks_block.dart';

class TasksScreen extends ConsumerWidget {
  const TasksScreen({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return SystemPage(
      instanceId: instanceId,
      title: strings.sysTasksTitle,
      onRefresh: (ref) => Future.wait([
        ref.read(statusTasksProvider(instanceId).notifier).reload(),
        ref.read(statusScheduledProvider(instanceId).notifier).reload(),
      ]),
      slivers: (context, ref) => [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TasksBlock(instanceId: instanceId),
              ScheduledBlock(instanceId: instanceId),
            ],
          ),
        ),
      ],
    );
  }
}

class ScheduledBlock extends ConsumerWidget {
  const ScheduledBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final commands =
        ref.watch(statusTasksProvider(instanceId))?.firstOrNull?.value ??
        const <ServerTask>[];
    final now = ref.watch(clockProvider)();
    return StatusSection<ScheduledTask>(
      title: strings.sysScheduledHeading,
      answers: ref.watch(statusScheduledProvider(instanceId)),
      onRetry: () => unawaited(
        ref.read(statusScheduledProvider(instanceId).notifier).reload(),
      ),
      body: (context, value) {
        if (value.isEmpty) return Text(strings.sysNoScheduled);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (task, state) in scheduleOrder(value, commands, now))
              ScheduledRow(task: task, state: state),
          ],
        );
      },
    );
  }
}

class ScheduledRow extends StatelessWidget {
  const ScheduledRow({required this.task, required this.state, super.key});

  final ScheduledTask task;
  final ScheduleState state;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final tones = ItemStateColors.ofContext(context);
    final (tone, icon, word) = switch (state) {
      ScheduleState.running => (
        tones.downloading,
        Icons.autorenew,
        strings.sysTaskRunning,
      ),
      ScheduleState.queued => (
        tones.unreleased,
        Icons.schedule,
        strings.sysTaskQueued,
      ),
      ScheduleState.overdue => (
        tones.needsAttention,
        Icons.warning_amber,
        strings.sysTaskOverdue,
      ),
      ScheduleState.scheduled => (
        tones.unreleased,
        Icons.event_repeat,
        strings.sysTaskScheduled,
      ),
    };
    final intervalText = task.intervalText;
    final every = task.interval != Duration.zero
        ? strings.sysTaskEvery(spanText(strings, intervalSpan(task.interval)))
        : intervalText != null
        ? preview(intervalText, cap: 80)
        : strings.sysTaskNoRepeat;
    final lastRun = task.lastRun;
    final last = lastRun == null
        ? strings.sysTaskNeverRun
        : strings.sysTaskLastRun(whenText(context, lastRun));
    final duration = task.lastDuration;
    final took = lastRun == null || duration == null
        ? null
        : switch (durationSpan(duration)) {
            final parts? => strings.sysTaskTook(spanText(strings, parts)),
            null => strings.sysTaskTookLittle,
          };
    final nextRun = task.nextRun;
    final nextRunText = task.nextRunText;
    final next = nextRun != null
        ? strings.sysTaskNextRun(whenText(context, nextRun))
        : nextRunText != null
        ? strings.sysTaskNextRun(preview(nextRunText, cap: 80))
        : strings.sysTaskNoNextRun;
    final lines = [every, last, ?took, next];
    return StatusRow(
      colors: stateColors(tone),
      icon: icon,
      word: word,
      title: task.name,
      lines: lines,
      sentence: [word, task.name, ...lines].join('. '),
    );
  }
}
