import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import '../models/setup_records.dart';
import 'prowlarr_source.dart';
import 'search_controller.dart';
import 'setup_controller.dart';

class SetupTab extends ConsumerStatefulWidget {
  const SetupTab({required this.source, super.key});

  final ProwlarrSource source;

  @override
  ConsumerState<SetupTab> createState() => _SetupTabState();
}

class _SetupTabState extends ConsumerState<SetupTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  Future<void> _refresh() async {
    final source = widget.source;
    await Future.wait([
      ref.read(applicationsProvider(source).notifier).refresh(),
      ref.read(downloadClientsProvider(source).notifier).refresh(),
      ref.read(tagsProvider(source).notifier).refresh(),
      ref.read(applicationProblemsProvider(source).notifier).refresh(),
      ref.read(indexersProvider(source).notifier).refresh(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final strings = ProwlarrLocalizations.of(context);
    final source = widget.source;
    final applications = ref.watch(applicationsProvider(source));
    final clients = ref.watch(downloadClientsProvider(source));
    final tags = ref.watch(tagsProvider(source));
    final problems = switch (ref.watch(applicationProblemsProvider(source))) {
      ViewData(:final value) => value,
      _ => const <ApplicationProblem>[],
    };
    final indexerNames = switch (ref.watch(indexersProvider(source))) {
      ViewData(:final value) => {
        for (final indexer in value) indexer.id: serverText(indexer.name),
      },
      _ => const <int, String?>{},
    };
    final applicationNames = switch (applications) {
      ViewData(:final value) => {
        for (final application in value)
          application.id: serverText(application.name),
      },
      _ => const <int, String?>{},
    };
    final tagLabels = switch (tags) {
      ViewData(:final value) => {
        for (final tag in value) tag.id: serverText(tag.label) ?? '${tag.id}',
      },
      _ => const <int, String>{},
    };

    return RefreshIndicator(
      onRefresh: _refresh,
      child: LayoutBuilder(
        builder: (context, constraints) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(
            left: screenMargin(constraints.maxWidth),
            right: screenMargin(constraints.maxWidth),
            top: 8,
            bottom: 8 + MediaQuery.viewPaddingOf(context).bottom,
          ),
          children: [
            Text(strings.setupNote),
            TextButton.icon(
              onPressed: () => unawaited(_refresh()),
              icon: const Icon(Icons.refresh),
              label: Text(strings.setupRefresh),
            ),
            _Section<SyncedApplication>(
              title: strings.applicationsTitle,
              note: strings.applicationsNote,
              icon: Icons.hub_outlined,
              empty: strings.applicationsNone,
              emptyStale: strings.applicationsNoneStale,
              state: applications,
              onRetry: () => unawaited(
                ref.read(applicationsProvider(source).notifier).refresh(),
              ),
              header: [
                for (final problem in problems)
                  if (!_named(problem, applications))
                    _Tile(
                      tone: _problemTone(context, problem),
                      icon: Icons.warning_amber,
                      title: strings.applicationProblemOther(
                        serverText(problem.message) ?? '',
                      ),
                    ),
              ],
              rows: (context, applications) => [
                for (final application in applications)
                  _ApplicationTile(
                    application,
                    problem: problems
                        .where(
                          (problem) => problem.names(application, applications),
                        )
                        .firstOrNull,
                    tags: [for (final id in application.tagIds) ?tagLabels[id]],
                    key: ValueKey(application.id),
                  ),
              ],
            ),
            _Section<ProwlarrDownloadClient>(
              title: strings.downloadClientsTitle,
              note: strings.downloadClientsNote,
              icon: Icons.download_for_offline_outlined,
              empty: strings.downloadClientsNone,
              emptyStale: strings.downloadClientsNoneStale,
              state: clients,
              onRetry: () => unawaited(
                ref.read(downloadClientsProvider(source).notifier).refresh(),
              ),
              rows: (context, clients) => [
                for (final client in clients)
                  _ClientTile(client, key: ValueKey(client.id)),
              ],
            ),
            _Section<ProwlarrTag>(
              title: strings.tagsTitle,
              icon: Icons.sell_outlined,
              empty: strings.tagsNone,
              emptyStale: strings.tagsNoneStale,
              state: tags,
              onRetry: () =>
                  unawaited(ref.read(tagsProvider(source).notifier).refresh()),
              rows: (context, tags) => [
                for (final tag in tags)
                  _TagTile(
                    tag,
                    applications: [
                      for (final id in tag.applicationIds)
                        applicationNames[id] ?? strings.applicationNumber(id),
                    ],
                    indexers: [
                      for (final id in tag.indexerIds)
                        indexerNames[id] ?? strings.historyIndexerNumber(id),
                    ],
                    key: ValueKey(tag.id),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  bool _named(
    ApplicationProblem problem,
    ViewState<List<SyncedApplication>> s,
  ) => switch (s) {
    ViewData(:final value) => value.any((one) => problem.names(one, value)),
    _ => false,
  };
}

StateTone _problemTone(BuildContext context, ApplicationProblem problem) {
  final colors = ItemStateColors.ofContext(context);
  return problem.isError ? colors.missing : colors.needsAttention;
}

class _Section<T> extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.empty,
    required this.emptyStale,
    required this.state,
    required this.onRetry,
    required this.rows,
    this.note,
    this.header = const [],
  });

  final String title;

  final String? note;

  final IconData icon;

  final String empty;

  final String emptyStale;

  final ViewState<List<T>> state;

  final VoidCallback onRetry;

  final List<Widget> header;

  final List<Widget> Function(BuildContext context, List<T> items) rows;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 4),
          child: Semantics(
            header: true,
            child: Row(
              children: [
                Icon(
                  icon,
                  size: MediaQuery.textScalerOf(context).scale(24),
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: theme.textTheme.titleLarge)),
              ],
            ),
          ),
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(note!),
          ),
        ...header,
        ...switch (state) {
          ViewLoading() => [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: CircularProgressIndicator(
                  semanticsLabel: UiLocalizations.of(context).loading,
                ),
              ),
            ),
          ],
          ViewError(:final failure) => _failed(context, strings, failure),
          ViewData(:final value, :final staleness) => [
            if (staleness?.failure case final failure?)
              ..._failed(context, strings, failure),
            if (value.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(staleness == null ? empty : emptyStale),
              ),
            ...rows(context, value),
          ],
        },
      ],
    );
  }

  List<Widget> _failed(
    BuildContext context,
    ProwlarrLocalizations strings,
    ServiceFailure failure,
  ) => [
    Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.setupSectionFailed(title)),
          Text(failureMessage(context, failure)),
        ],
      ),
    ),
    Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(
        onPressed: onRetry,
        child: Text(UiLocalizations.of(context).retry),
      ),
    ),
  ];
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.tone,
    required this.icon,
    required this.title,
    this.status,
    this.lines = const [],
  });

  final StateTone tone;

  final IconData icon;

  final String title;

  final String? status;

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: StateAccent.toned(
        tone: tone,
        child: MergeSemantics(
          child: ListTile(
            tileColor: tone.container,
            titleAlignment: ListTileTitleAlignment.top,
            leading: Icon(icon, color: tone.accent),
            title: Text(title),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (status != null)
                  Text(
                    status!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: tone.onContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                for (final line in lines) Text(line),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ApplicationTile extends StatelessWidget {
  const _ApplicationTile(
    this.application, {
    required this.problem,
    required this.tags,
    super.key,
  });

  final SyncedApplication application;

  final ApplicationProblem? problem;

  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final (tone, icon, status) = switch ((application, problem)) {
      (_, final found?) => (
        _problemTone(context, found),
        found.isError ? Icons.error_outline : Icons.warning_amber,
        strings.applicationProblem(serverText(found.message) ?? ''),
      ),
      (SyncedApplication(enabled: false), _) => (
        colors.unmonitored,
        Icons.block,
        strings.applicationOff,
      ),
      (SyncedApplication(syncLevel: SyncLevel.fullSync), _) => (
        colors.downloaded,
        Icons.sync,
        strings.applicationSyncFull,
      ),
      (SyncedApplication(syncLevel: SyncLevel.addOnly), _) => (
        colors.partial,
        Icons.sync_alt,
        strings.applicationSyncAddOnly,
      ),
      (SyncedApplication(syncLevel: SyncLevel.disabled), _) => (
        colors.unmonitored,
        Icons.sync_disabled,
        strings.applicationSyncDisabled,
      ),
      _ => (
        colors.unmonitored,
        Icons.help_outline,
        strings.applicationSyncUnknown,
      ),
    };
    return _Tile(
      tone: tone,
      icon: icon,
      title: serverText(application.name) ?? '${application.id}',
      status: status,
      lines: [
        ?serverText(application.kind),
        if (problem != null)
          switch ((application.enabled, application.syncLevel)) {
            (false, _) => strings.applicationOff,
            (_, SyncLevel.fullSync) => strings.applicationSyncFull,
            (_, SyncLevel.addOnly) => strings.applicationSyncAddOnly,
            (_, SyncLevel.disabled) => strings.applicationSyncDisabled,
            _ => strings.applicationSyncUnknown,
          },
        tags.isEmpty
            ? strings.applicationTagsNone
            : strings.applicationTags(tags.join(', ')),
      ],
    );
  }
}

class _ClientTile extends StatelessWidget {
  const _ClientTile(this.client, {super.key});

  final ProwlarrDownloadClient client;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final shared = UiLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    return _Tile(
      tone: client.enabled ? colors.downloaded : colors.unmonitored,
      icon: client.enabled ? Icons.check_circle_outline : Icons.block,
      title: serverText(client.name) ?? '${client.id}',
      status: client.enabled
          ? strings.downloadClientOn
          : strings.downloadClientOff,
      lines: [
        ?switch (client.protocol) {
          DownloadProtocol.torrent => shared.releaseTorrent,
          DownloadProtocol.usenet => shared.releaseUsenet,
          DownloadProtocol.unknown => null,
        },
        if (client.priority case final priority?)
          strings.downloadClientPriority(priority),
      ],
    );
  }
}

class _TagTile extends StatelessWidget {
  const _TagTile(
    this.tag, {
    required this.applications,
    required this.indexers,
    super.key,
  });

  final ProwlarrTag tag;

  final List<String> applications;

  final List<String> indexers;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    return _Tile(
      tone: tag.unused ? colors.unmonitored : colors.unreleased,
      icon: Icons.sell_outlined,
      title: serverText(tag.label) ?? '${tag.id}',
      status: tag.unused ? strings.tagUnused : null,
      lines: [
        if (applications.isNotEmpty)
          strings.tagApplications(applications.join(', ')),
        if (indexers.isNotEmpty) strings.tagIndexers(indexers.join(', ')),
        if (tag.otherUses > 0) strings.tagOtherUses(tag.otherUses),
      ],
    );
  }
}
