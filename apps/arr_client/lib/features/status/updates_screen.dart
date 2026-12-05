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
import 'system_page.dart';

class UpdatesScreen extends ConsumerWidget {
  const UpdatesScreen({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return SystemPage(
      instanceId: instanceId,
      title: strings.sysUpdatesTitle,
      onRefresh: (ref) =>
          ref.read(statusUpdatesProvider(instanceId).notifier).reload(),
      slivers: (context, ref) => [
        SliverToBoxAdapter(
          child: StatusSection<ServerUpdate>(
            title: strings.sysFactVersion,
            answers: ref.watch(statusUpdatesProvider(instanceId)),
            onRetry: () => unawaited(
              ref.read(statusUpdatesProvider(instanceId).notifier).reload(),
            ),
            body: (context, value) => UpdatesBody(updates: value),
          ),
        ),
      ],
    );
  }
}

class UpdatesBody extends StatelessWidget {
  const UpdatesBody({required this.updates, super.key});

  final List<ServerUpdate> updates;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (updates.isEmpty)
          Text(strings.sysNoVersions)
        else
          AvailabilityRow(updates: updates),
        StatusRow(
          colors: serviceColors(ServiceStatusColors.of(context).neutral),
          icon: Icons.dns_outlined,
          word: strings.sysUpdateOnServerHeading,
          title: strings.sysUpdateOnServerBody,
          sentence:
              '${strings.sysUpdateOnServerHeading}. '
              '${strings.sysUpdateOnServerBody}',
        ),
        if (updates.isNotEmpty) ...[
          Semantics(
            header: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 4),
              child: Text(
                strings.sysVersionsHeading,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          for (final update in updates)
            VersionTile(
              key: ValueKey(update.version),
              update: update,
              initiallyExpanded: update.latest,
            ),
        ],
      ],
    );
  }
}

class AvailabilityRow extends StatelessWidget {
  const AvailabilityRow({required this.updates, super.key});

  final List<ServerUpdate> updates;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final tones = ItemStateColors.ofContext(context);
    final (tone, icon, word) = switch (updateAvailability(updates)) {
      UpdateAvailability.upToDate => (
        tones.downloaded,
        Icons.check_circle,
        strings.sysUpdateUpToDate,
      ),
      UpdateAvailability.available => (
        tones.needsAttention,
        Icons.system_update,
        strings.sysUpdateAvailable,
      ),
      UpdateAvailability.unknown => (
        tones.unmonitored,
        Icons.help_outline,
        strings.sysUpdateUnknown,
      ),
    };
    final installed = installedUpdate(updates);
    final latest = latestUpdate(updates);
    final released = latest?.releasedAt;
    final lines = [
      installed == null
          ? strings.sysUpdateInstalledNone
          : strings.sysUpdateInstalled(installed.version),
      ?switch (latest) {
        final update? => strings.sysUpdateLatest(update.version),
        null => null,
      },
      ?switch (released) {
        final day? => strings.sysUpdateReleased(formatDay(context, day)),
        null => null,
      },
    ];
    return StatusRow(
      colors: stateColors(tone),
      icon: icon,
      word: word,
      lines: lines,
      sentence: [word, ...lines].join('. '),
    );
  }
}

class VersionTile extends StatelessWidget {
  const VersionTile({
    required this.update,
    this.initiallyExpanded = false,
    super.key,
  });

  final ServerUpdate update;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tags = [
      if (update.installed) strings.sysVersionInstalled,
      if (update.latest) strings.sysVersionLatest,
    ];
    final released = update.releasedAt;
    final subtitle = [
      ...tags,
      if (released != null)
        strings.sysUpdateReleased(formatDay(context, released)),
    ];
    return ExpansionTile(
      initiallyExpanded: initiallyExpanded,
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      title: Text(update.version, style: theme.textTheme.titleSmall),
      subtitle: subtitle.isEmpty ? null : Text(subtitle.join(' · ')),
      children: [
        if (!update.hasChanges) Text(strings.sysNoChanges),
        if (update.added.isNotEmpty)
          _Changes(heading: strings.sysChangesNew, lines: update.added),
        if (update.fixed.isNotEmpty)
          _Changes(heading: strings.sysChangesFixed, lines: update.fixed),
      ],
    );
  }
}

class _Changes extends StatelessWidget {
  const _Changes({required this.heading, required this.lines});

  final String heading;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 2),
          child: Text(heading, style: theme.textTheme.labelLarge),
        ),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text('• ${serverText(line) ?? ''}'),
          ),
      ],
    );
  }
}
