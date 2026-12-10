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

class TasksBlock extends ConsumerWidget {
  const TasksBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return StatusSection<ServerTask>(
      title: strings.sysTasksHeading,
      answers: ref.watch(statusTasksProvider(instanceId)),
      onRetry: () => unawaited(
        ref.read(statusTasksProvider(instanceId).notifier).reload(),
      ),
      body: (context, value) {
        final running = runningTasks(value);
        final finished = finishedTasks(value);
        if (finished.isEmpty) {
          if (running.isEmpty) return Text(strings.sysNoTasks);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final task in running) TaskRow(task: task)],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (running.isEmpty) Text(strings.sysNoTasks),
            for (final task in running) TaskRow(task: task),
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 4),
              child: Semantics(
                header: true,
                child: Text(
                  strings.sysFinishedHeading,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ),
            Text(strings.sysFinishedNote),
            for (final task in finished) TaskRow(task: task),
          ],
        );
      },
    );
  }
}

class TaskRow extends StatelessWidget {
  const TaskRow({required this.task, super.key});

  final ServerTask task;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final tones = ItemStateColors.ofContext(context);
    final started = task.status == CommandStatus.started;
    final (tone, icon, word) = switch (task.status) {
      CommandStatus.started => (
        tones.downloading,
        Icons.autorenew,
        strings.sysTaskRunning,
      ),
      CommandStatus.failed => (
        tones.missing,
        Icons.error_outline,
        strings.sysTaskFailed,
      ),
      CommandStatus.completed => (
        tones.downloaded,
        Icons.check_circle_outline,
        strings.sysTaskCompleted,
      ),
      _ => (tones.unreleased, Icons.schedule, strings.sysTaskQueued),
    };
    final at = switch (task.status) {
      CommandStatus.failed || CommandStatus.completed => task.ended,
      _ => started ? task.started ?? task.queued : task.queued,
    };
    String when(DateTime instant) => strings.sysDateTime(
      formatDay(context, instant),
      formatTime(context, instant),
    );
    final time = switch (at) {
      final instant? => switch (task.status) {
        CommandStatus.failed ||
        CommandStatus.completed => strings.sysTaskFinishedAt(when(instant)),
        _ =>
          started
              ? strings.sysTaskStarted(when(instant))
              : strings.sysTaskQueuedAt(when(instant)),
      },
      null => null,
    };
    final progress = task.progress;
    final done = progress == null
        ? null
        : strings.sysTaskProgress((progress * 100).round());
    final detail = switch (task.detail) {
      final text? when text.trim().isNotEmpty => preview(text, cap: 200),
      _ => null,
    };
    final lines = [?time, ?done, ?detail];
    return StatusRow(
      colors: stateColors(tone),
      icon: icon,
      word: word,
      title: task.title,
      lines: lines,
      sentence: [word, task.title, ...lines].join('. '),
    );
  }
}
