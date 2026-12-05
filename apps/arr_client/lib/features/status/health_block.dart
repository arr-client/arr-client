library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/health_wording.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../home/open_link.dart';
import 'status_data.dart';
import 'status_logic.dart';
import 'status_row.dart';
import 'status_section.dart';

class HealthBlock extends ConsumerWidget {
  const HealthBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return StatusSection<HealthIssue>(
      title: strings.sysHealthHeading,
      answers: ref.watch(statusHealthProvider(instanceId)),
      onRetry: () => unawaited(
        ref.read(statusHealthProvider(instanceId).notifier).reload(),
      ),
      body: (context, value) => value.isEmpty
          ? StatusRow(
              colors: serviceColors(ServiceStatusColors.of(context).connected),
              icon: Icons.check_circle_outline,
              word: strings.homeNoProblems,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final issue in healthByLevel(value))
                  HealthRow(issue: issue),
              ],
            ),
    );
  }
}

class HealthRow extends StatelessWidget {
  const HealthRow({required this.issue, super.key});

  final HealthIssue issue;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final tones = ServiceStatusColors.of(context);
    final (tone, icon, level) = switch (issue.level) {
      HealthLevel.error => (
        tones.problem,
        Icons.error_outline,
        strings.homeHealthError,
      ),
      HealthLevel.warning => (
        tones.warning,
        Icons.warning_amber_outlined,
        strings.homeHealthWarning,
      ),
      HealthLevel.notice => (
        tones.neutral,
        Icons.info_outline,
        strings.homeHealthNotice,
      ),
      HealthLevel.unknown => (
        tones.neutral,
        Icons.help_outline,
        strings.homeHealthUnknown,
      ),
    };
    final wording = healthWording(strings, issue);
    final url = issue.helpUrl;
    final colors = serviceColors(tone);
    return StatusRow(
      colors: colors,
      icon: icon,
      word: level,
      title: wording.text,
      lines: [strings.sysHealthSource(issue.source), ?wording.key],
      sentence: [
        strings.sysHealthSentence(level, wording.text),
        strings.sysHealthSource(issue.source),
      ].join('. '),
      action: url == null || !isWebPage(url)
          ? null
          : IconButton(
              style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
              color: colors.onContainer,
              icon: const Icon(Icons.open_in_new),
              tooltip: strings.homeHealthHelp(wording.text),
              onPressed: () => unawaited(openWebPage(context, url)),
            ),
    );
  }
}
