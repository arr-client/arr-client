library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/today.dart';
import 'status_data.dart';
import 'status_section.dart';

class AboutBlock extends ConsumerWidget {
  const AboutBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return StatusSection<SystemStatus>(
      title: strings.sysAboutHeading,
      answers: ref.watch(statusAboutProvider(instanceId)),
      onRetry: () => unawaited(
        ref.read(statusAboutProvider(instanceId).notifier).reload(),
      ),
      body: (context, value) => value.isEmpty
          ? const SizedBox.shrink()
          : FactList(
              aboutFacts(context, value.first, ref.read(clockProvider)()),
            ),
    );
  }
}

String _titleCase(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

String _when(BuildContext context, DateTime instant) =>
    AppLocalizations.of(context)
        .sysDateTime(formatDay(context, instant), formatTime(context, instant));

List<(String, String)> aboutFacts(
  BuildContext context,
  SystemStatus status,
  DateTime now,
) {
  final strings = AppLocalizations.of(context);
  String pair(String? name, String? version) => switch ((name, version)) {
    (final name?, final version?) => strings.sysPair(name, version),
    (final name?, null) => name,
    (null, final version?) => version,
    _ => '',
  };
  final package = status.packageVersion;
  final author = status.packageAuthor;
  final runtime = pair(status.runtimeName, status.runtimeVersion);
  final system = pair(status.osName, status.osVersion);
  final database = pair(
    status.databaseType == null ? null : _titleCase(status.databaseType!),
    status.databaseVersion,
  );
  final uptime = status.uptime(now);
  final started = status.startTime;
  return [
    (strings.sysFactVersion, status.version),
    if (status.instanceName case final name?) (strings.sysFactName, name),
    if (status.branch case final branch?) (strings.sysFactBranch, branch),
    if (status.buildTime case final built?)
      (strings.sysFactBuilt, _when(context, built)),
    if (package != null)
      (
        strings.sysFactPackage,
        author == null ? package : strings.sysPackageBy(package, author),
      ),
    if (status.packageUpdateMechanism case final mechanism?)
      (strings.sysFactUpdates, mechanism),
    if (runtime.isNotEmpty) (strings.sysFactRuntime, runtime),
    if (system.isNotEmpty) (strings.sysFactOs, system),
    if (status.isDocker) (strings.sysFactDocker, strings.sysYes),
    if (status.isContainerized) (strings.sysFactContainer, strings.sysYes),
    if (database.isNotEmpty) (strings.sysFactDatabase, database),
    if (status.migrationVersion case final migration?)
      (strings.sysFactMigration, '$migration'),
    if (status.appDataPath case final path?) (strings.sysFactAppData, path),
    if (status.startupPath case final path?) (strings.sysFactStartup, path),
    (strings.sysFactUrlBase, status.urlBase ?? strings.sysNone),
    if (status.mode case final mode?) (strings.sysFactMode, _titleCase(mode)),
    if (started != null) (strings.sysFactStarted, _when(context, started)),
    if (uptime != null)
      (strings.sysFactUptime, formatDuration(context, uptime)),
  ];
}
