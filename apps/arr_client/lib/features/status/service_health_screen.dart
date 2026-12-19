library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/health_wording.dart';
import '../../app/navigation/destinations.dart';
import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../activity/queue/queue_controller.dart';
import '../activity/queue/queue_view_controller.dart';
import '../activity/queue/queue_watch.dart';
import '../calendar/service_answer.dart';
import '../home/dashboard/client_board_data.dart';
import '../home/disk_space_section.dart';
import '../home/home_data.dart';
import '../home/home_section.dart';
import '../home/open_link.dart';

class ServiceHealthScreen extends ConsumerWidget {
  const ServiceHealthScreen({super.key});

  Future<void> _refresh(WidgetRef ref, List<String> torrentClients) =>
      Future.wait([
        ref.read(healthProvider.notifier).reload(),
        ref.read(diskSpaceProvider.notifier).reload(),
        ref.read(queueProvider.notifier).refresh(),
        for (final id in torrentClients)
          ref.read(clientBoardProvider(id).notifier).reload(),
      ]);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final scope = ref.watch(scopeProvider);
    final services = [
      for (final active in scope?.instances ?? const <ActiveInstance>[])
        if (active.instance.enabled) active,
    ];
    final torrentClients = [
      for (final active in services)
        if (active.capability(CapabilityKind.downloadProgress)
            is TorrentClientOverview)
          active.instance.id,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.serviceHealthTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.serviceHealthRefresh,
            onPressed: () => unawaited(_refresh(ref, torrentClients)),
          ),
        ],
      ),
      body: QueueWatch(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final margin = screenMargin(constraints.maxWidth);
            final rows = _rows(context, ref, services);
            return ListTileTheme.merge(
              contentPadding: EdgeInsets.symmetric(horizontal: margin),
              child: RefreshIndicator(
                onRefresh: () => _refresh(ref, torrentClients),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: rows.length,
                  itemBuilder: (context, index) => rows[index],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _rows(
    BuildContext context,
    WidgetRef ref,
    List<ActiveInstance> services,
  ) {
    final strings = AppLocalizations.of(context);
    final health = ref.watch(healthProvider);
    final disks = ref.watch(diskSpaceProvider);
    final queues = ref.watch(queueProvider);
    return [
      HomeNote(strings.serviceHealthIntro),
      if (services.isEmpty) HomeNote(strings.serviceHealthNone),
      for (final active in services)
        ..._service(
          context,
          ref,
          active,
          health: health?.where((a) => a.instanceId == active.instance.id),
          disks: disks?.where((a) => a.instanceId == active.instance.id),
          queue: queues.queue(active.instance.id),
        ),
    ];
  }

  List<Widget> _service(
    BuildContext context,
    WidgetRef ref,
    ActiveInstance active, {
    required Iterable<ServiceAnswer<HealthIssue>>? health,
    required Iterable<ServiceAnswer<DiskSpace>>? disks,
    required InstanceQueue? queue,
  }) {
    final strings = AppLocalizations.of(context);
    final id = active.instance.id;
    final healthAnswers =
        health?.toList() ?? const <ServiceAnswer<HealthIssue>>[];
    final diskAnswers = disks?.toList() ?? const <ServiceAnswer<DiskSpace>>[];
    final signedOut =
        active.instance.authFailed ||
        switch (active.connection) {
          ConnectionOffline(failure: AuthFailed() || PermissionDenied()) =>
            true,
          _ => false,
        };
    final offline = !signedOut && active.connection is ConnectionOffline;
    final checking = active.connection is ConnectionProbing;
    final board =
        active.capability(CapabilityKind.downloadProgress)
            is TorrentClientOverview
        ? ref.watch(clientBoardProvider(id))
        : null;
    final summaries =
        board?.where((a) => a.instanceId == id).toList() ??
        const <ServiceAnswer<ClientSummary>>[];
    final summary = summaries.firstOrNull?.value?.firstOrNull;
    final hasStatus = active.capability(CapabilityKind.health) is SystemReports;

    return [
      _Heading(
        name: active.instance.name,
        type: active.module.descriptor.displayName,
        link: signedOut
            ? _Link.signedOut
            : offline
            ? _Link.unreachable
            : checking
            ? _Link.checking
            : _Link.reachable,
      ),
      if (signedOut)
        ListTile(
          minVerticalPadding: 12,
          leading: const Icon(Icons.no_accounts_outlined),
          title: Text(strings.serviceHealthSignIn),
          onTap: () => context.go(editInstanceLocation(id)),
        ),
      if (offline) _Retry(instanceId: id, checking: checking),
      if (healthAnswers.isNotEmpty) ...[
        _Subheading(strings.homeHealth),
        ...homeServiceStates(
          context,
          healthAnswers,
          onRetry: (id) => unawaited(
            ref.read(healthProvider.notifier).reload(instanceId: id),
          ),
        ),
        for (final answer in healthAnswers) ...[
          for (final issue in _ordered(answer.value)) _IssueTile(issue: issue),
          if (answer.value != null && answer.value!.isEmpty)
            HomeNote(strings.homeNoProblems),
          if (answer.fetchedAt case final at?)
            HomeNote(strings.serviceHealthReadAt(formatTime(context, at))),
        ],
      ],
      if (diskAnswers.isNotEmpty) ...[
        _Subheading(strings.homeDiskSpace),
        ...homeServiceStates(
          context,
          diskAnswers,
          onRetry: (id) => unawaited(
            ref.read(diskSpaceProvider.notifier).reload(instanceId: id),
          ),
        ),
        for (final answer in diskAnswers)
          if (answer.value case final list?) ...[
            for (final disk in list) DiskSpaceTile(disk: disk),
            if (list.isEmpty) HomeNote(strings.homeNoDisks),
          ],
      ],
      if (queue != null || summaries.isNotEmpty) ...[
        _Subheading(strings.serviceHealthDownloads),
        if (queue != null) ..._downloads(context, ref, queue),
        ...homeServiceStates(
          context,
          summaries,
          onRetry: (id) =>
              unawaited(ref.read(clientBoardProvider(id).notifier).reload()),
        ),
        if (summary != null) ...[
          if (summary.errored > 0)
            _Fact(
              icon: Icons.dangerous_outlined,
              text: strings.attentionTorrents(summary.errored),
            ),
          if (summary.stalled > 0)
            _Fact(
              icon: Icons.hourglass_empty,
              text: strings.serviceHealthStalled(summary.stalled),
            ),
        ],
      ],
      if (hasStatus)
        ListTile(
          minVerticalPadding: 12,
          leading: const Icon(Icons.monitor_heart_outlined),
          title: Text(strings.serviceHealthStatus),
          trailing: const Icon(Icons.chevron_right),
          onTap: () =>
              unawaited(context.push<void>(instanceStatusLocation(id))),
        ),
    ];
  }

  List<Widget> _downloads(
    BuildContext context,
    WidgetRef ref,
    InstanceQueue queue,
  ) {
    final strings = AppLocalizations.of(context);
    final items = queue.items;
    if (items == null) {
      return [HomeNote(strings.serviceHealthDownloadsUnknown)];
    }
    final tally = QueueTally.of(items, instanceId: queue.instance.instance.id);
    final stuck = tally.errors + tally.warnings;
    return [
      if (stuck == 0)
        HomeNote(strings.serviceHealthDownloadsClear)
      else
        ListTile(
          minVerticalPadding: 12,
          leading: const Icon(Icons.report_problem_outlined),
          title: Text(strings.attentionQueue(stuck)),
          subtitle: Text(strings.serviceHealthOpenDownloads),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            ref
                .read(queueViewProvider.notifier)
                .filter(
                  const QueueFilter(statuses: {QueueStatusFilter.warning}),
                );
            context.go(activityLocation(ActivityTab.queue.name));
          },
        ),
      if (queue.isStale) HomeNote(strings.serviceHealthDownloadsOld),
    ];
  }

  static List<HealthIssue> _ordered(List<HealthIssue>? issues) => [
    for (final level in const [
      HealthLevel.error,
      HealthLevel.warning,
      HealthLevel.unknown,
      HealthLevel.notice,
    ])
      for (final issue in issues ?? const <HealthIssue>[])
        if (issue.level == level) issue,
  ];
}

enum _Link { reachable, unreachable, signedOut, checking }

class _Heading extends StatelessWidget {
  const _Heading({required this.name, required this.type, required this.link});

  final String name;
  final String type;
  final _Link link;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final margin = ListTileTheme.of(context).contentPadding ?? EdgeInsets.zero;
    final (label, color) = switch (link) {
      _Link.reachable => (
        strings.serviceHealthReachable,
        theme.colorScheme.outline,
      ),
      _Link.unreachable => (
        strings.serviceHealthUnreachable,
        theme.colorScheme.error,
      ),
      _Link.signedOut => (
        strings.serviceHealthSignedOut,
        theme.colorScheme.error,
      ),
      _Link.checking => (
        strings.serviceHealthChecking,
        theme.colorScheme.outline,
      ),
    };
    return Padding(
      padding: margin.add(const EdgeInsets.only(top: 24, bottom: 4)),
      child: Semantics(
        header: true,
        container: true,
        label: strings.serviceHealthSection(name, type),
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: theme.textTheme.titleMedium),
              Text(
                type,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  _Dot(color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Subheading extends StatelessWidget {
  const _Subheading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final margin = ListTileTheme.of(context).contentPadding ?? EdgeInsets.zero;
    return Padding(
      padding: margin.add(const EdgeInsets.only(top: 12, bottom: 4)),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: DecoratedBox(
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: const SizedBox.square(dimension: 10),
    ),
  );
}

class _Retry extends ConsumerWidget {
  const _Retry({required this.instanceId, required this.checking});

  final String instanceId;
  final bool checking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: TextButton(
          onPressed: checking
              ? null
              : () => ref.read(appServicesProvider).prober.probe(instanceId),
          child: Text(checking ? strings.checkingAgain : strings.tryAgain),
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: ListTile(
      minVerticalPadding: 12,
      leading: Icon(
        icon,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      title: Text(text),
    ),
  );
}

class _IssueTile extends StatelessWidget {
  const _IssueTile({required this.issue});

  final HealthIssue issue;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final (icon, dot, level) = switch (issue.level) {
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
        colors.outline,
        strings.homeHealthNotice,
      ),
      HealthLevel.unknown => (
        Icons.help_outline,
        colors.outline,
        strings.homeHealthUnknown,
      ),
    };
    final wording = healthWording(strings, issue);
    final url = issue.helpUrl;
    final help = url != null && isWebPage(url);
    return ListTile(
      minVerticalPadding: 12,
      leading: Icon(icon, color: colors.onSurfaceVariant),
      title: Text(wording.text),
      subtitle: Row(
        children: [
          _Dot(color: dot),
          const SizedBox(width: 8),
          Expanded(child: Text([level, ?wording.key].join(' · '))),
        ],
      ),
      trailing: !help
          ? null
          : IconButton(
              icon: const Icon(Icons.open_in_new),
              tooltip: strings.homeHealthHelp(wording.text),
              onPressed: () => unawaited(openWebPage(context, url)),
            ),
    );
  }
}
