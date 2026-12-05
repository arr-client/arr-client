import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/health_wording.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'home_data.dart';
import 'home_section.dart';
import 'open_link.dart';

class HealthSection extends ConsumerWidget {
  const HealthSection({this.instanceId, super.key});

  final String? instanceId;

  static const _order = [
    HealthLevel.error,
    HealthLevel.warning,
    HealthLevel.unknown,
    HealthLevel.notice,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final answers = ref.watch(healthProvider)?.forInstance(instanceId);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final issues = [
      for (final level in _order)
        for (final answer in answers)
          for (final issue in answer.value ?? const <HealthIssue>[])
            if (issue.level == level) (answer.name, issue),
    ];

    return HomeSection(
      title: strings.homeHealth,
      children: [
        ...homeServiceStates(
          context,
          answers,
          onRetry: (id) => unawaited(
            ref.read(healthProvider.notifier).reload(instanceId: id),
          ),
        ),
        for (final (service, issue) in issues)
          _IssueTile(
            issue: issue,
            service: answers.length > 1 ? service : null,
          ),
        if (issues.isEmpty && answers.anyRead)
          HomeNote(
            answers.allRead
                ? strings.homeNoProblems
                : strings.homeNoProblemsKnown,
          ),
      ],
    );
  }
}

class _IssueTile extends StatelessWidget {
  const _IssueTile({required this.issue, required this.service});

  final HealthIssue issue;

  final String? service;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final (icon, color, level) = switch (issue.level) {
      HealthLevel.error => (
        Icons.error_outline,
        colors.error,
        strings.homeHealthError,
      ),
      HealthLevel.warning => (
        Icons.warning_amber_outlined,
        colors.tertiary,
        strings.homeHealthWarning,
      ),
      HealthLevel.notice => (
        Icons.info_outline,
        colors.onSurfaceVariant,
        strings.homeHealthNotice,
      ),
      HealthLevel.unknown => (
        Icons.help_outline,
        colors.onSurfaceVariant,
        strings.homeHealthUnknown,
      ),
    };
    final url = issue.helpUrl;
    final wording = healthWording(strings, issue);
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(wording.text),
      subtitle: Text(
        [
          [level, ?service].join(' · '),
          ?wording.key,
        ].join('\n'),
      ),
      trailing: url == null || !isWebPage(url)
          ? null
          : IconButton(
              icon: const Icon(Icons.open_in_new),
              tooltip: strings.homeHealthHelp(wording.text),
              onPressed: () => unawaited(openWebPage(context, url)),
            ),
    );
  }
}
