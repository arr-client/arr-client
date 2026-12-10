library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/today.dart';
import '../home/open_link.dart';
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
          : _About(value.first, ref.read(clockProvider)()),
    );
  }
}

class _About extends StatelessWidget {
  const _About(this.status, this.now);

  final SystemStatus status;

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final facts = aboutFacts(context, status, now);
    final links = packageLinks(status);
    if (links.isEmpty) return FactList(facts);
    final after =
        facts.indexWhere((fact) => fact.$1 == strings.sysFactPackage) + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FactList(facts.sublist(0, after)),
        for (final (name, url) in links) _PackageLink(name, url),
        FactList(facts.sublist(after)),
      ],
    );
  }
}

class _PackageLink extends StatelessWidget {
  const _PackageLink(this.name, this.url);

  final String name;

  final Uri url;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    void open() => unawaited(openWebPage(context, url));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        container: true,
        button: true,
        label: strings.sysPackageLinkSpoken(name),
        excludeSemantics: true,
        onTap: open,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: open,
          icon: const Icon(Icons.open_in_new),
          label: Text(strings.sysPackageLink(name)),
        ),
      ),
    );
  }
}

final _markdownLink = RegExp(r'\[([^\[\]]*)\]\(([^()\s]*)\)');

String _linkName(Match match) => match[1]!.isEmpty ? match[2]! : match[1]!;

String _plain(String text) => text.replaceAllMapped(_markdownLink, _linkName);

List<(String, Uri)> packageLinks(SystemStatus status) => [
  if (status.packageVersion != null)
    for (final text in [status.packageVersion, status.packageAuthor])
      for (final match in _markdownLink.allMatches(text ?? ''))
        if (Uri.tryParse(match[2]!) case final url? when isWebPage(url))
          (_linkName(match), url),
];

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
        author == null
            ? _plain(package)
            : strings.sysPackageBy(_plain(package), _plain(author)),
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
    if (status.timeZone case final zone?) (strings.sysFactTimeZone, zone),
    for (final linked in status.linkedVersions) (linked.name, linked.version),
    if (started != null) (strings.sysFactStarted, _when(context, started)),
    if (uptime != null)
      (strings.sysFactUptime, formatDuration(context, uptime)),
  ];
}
