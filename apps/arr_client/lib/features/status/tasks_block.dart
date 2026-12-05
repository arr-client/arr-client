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
        if (running.isEmpty) return Text(strings.sysNoTasks);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final task in running) TaskRow(task: task)],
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
    final (tone, icon, word) = started
        ? (tones.downloading, Icons.autorenew, strings.sysTaskRunning)
        : (tones.unreleased, Icons.schedule, strings.sysTaskQueued);
    final at = started ? task.started ?? task.queued : task.queued;
    String when(DateTime instant) => strings.sysDateTime(
      formatDay(context, instant),
      formatTime(context, instant),
    );
    final time = switch (at) {
      final instant? =>
        started
            ? strings.sysTaskStarted(when(instant))
            : strings.sysTaskQueuedAt(when(instant)),
      null => null,
    };
    return StatusRow(
      colors: stateColors(tone),
      icon: icon,
      word: word,
      title: task.title,
      lines: [?time],
      sentence: [word, task.title, ?time].join('. '),
    );
  }
}
