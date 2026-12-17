library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/qbittorrent_localizations.dart';
import '../models/torrent_detail.dart';
import 'torrent_detail_card.dart';
import 'torrent_detail_controllers.dart';

typedef Row3 = (IconData, String, String);

class DetailsTab extends ConsumerStatefulWidget {
  const DetailsTab({required this.partKey, required this.header, super.key});

  final PartKey partKey;

  final Widget header;

  @override
  ConsumerState<DetailsTab> createState() => _DetailsTabState();
}

class _DetailsTabState extends ConsumerState<DetailsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final partKey = widget.partKey;
    final header = widget.header;
    final strings = QbittorrentLocalizations.of(context);
    final controller = ref.read(torrentDetailsProvider(partKey).notifier);
    return RefreshIndicator(
      onRefresh: () async {
        final ok = await controller.reload();
        if (context.mounted) VisiblePoller.restart(context, ok: ok);
      },
      child: StateScaffold<TorrentDetails>(
        state: ref.watch(torrentDetailsProvider(partKey)),
        onRetry: controller.reload,
        itemId: partKey.hash,
        builder: (context, details, {required isStale}) {
          final colors = ItemStateColors.ofContext(context);
          String when(DateTime? instant) => instant == null
              ? strings.torrentDetailNever
              : formatDayAndTime(context, instant.toLocal());
          String span(Duration? duration) => duration == null
              ? strings.torrentDetailUnknown
              : formatDuration(context, duration);
          final transfer = <Row3>[
            (
              Icons.straighten,
              strings.torrentDetailSize,
              formatBytes(context, details.totalSize),
            ),
            (
              Icons.south,
              strings.torrentDetailDownloaded,
              formatBytes(context, details.downloaded),
            ),
            (
              Icons.north,
              strings.torrentDetailUploaded,
              formatBytes(context, details.uploaded),
            ),
            (
              Icons.delete_sweep_outlined,
              strings.torrentDetailWasted,
              formatBytes(context, details.wasted),
            ),
            (
              Icons.balance,
              strings.torrentDetailRatio,
              details.ratio < 0
                  ? strings.torrentFactRatioAbove
                  : details.ratio.toStringAsFixed(2),
            ),
            (
              Icons.speed,
              strings.torrentDetailSpeed,
              '${strings.torrentFactDown(formatSpeed(context, details.downSpeed))}, '
                  '${strings.torrentFactUp(formatSpeed(context, details.upSpeed))}',
            ),
            (
              Icons.speed,
              strings.torrentDetailAverage,
              '${strings.torrentFactDown(formatSpeed(context, details.downAverage))}, '
                  '${strings.torrentFactUp(formatSpeed(context, details.upAverage))}',
            ),
            (
              Icons.schedule,
              strings.torrentDetailEta,
              span(details.progress >= 1 ? null : details.eta),
            ),
          ];
          final dates = <Row3>[
            (Icons.event, strings.torrentDetailAdded, when(details.addedOn)),
            (
              Icons.event_available,
              strings.torrentDetailCompleted,
              when(details.completedOn),
            ),
            if (details.createdOn != null)
              (
                Icons.edit_calendar_outlined,
                strings.torrentDetailCreated,
                when(details.createdOn),
              ),
            (
              Icons.visibility_outlined,
              strings.torrentDetailLastSeen,
              when(details.lastSeenComplete),
            ),
            (
              Icons.timer_outlined,
              strings.torrentDetailActive,
              span(details.activeTime),
            ),
            (
              Icons.upload,
              strings.torrentDetailSeeding,
              span(details.seedingTime),
            ),
          ];
          final swarm = <Row3>[
            (
              Icons.grid_view,
              strings.torrentDetailPieces,
              strings.torrentDetailPiecesValue(
                details.piecesHave,
                details.piecesTotal,
                formatBytes(context, details.pieceSize),
              ),
            ),
            (
              Icons.lan_outlined,
              strings.torrentDetailConnections,
              '${details.connections}',
            ),
            (
              Icons.group_outlined,
              strings.torrentDetailSeeds,
              strings.torrentDetailSwarm(details.seeds, details.seedsTotal),
            ),
            (
              Icons.groups_outlined,
              strings.torrentDetailPeers,
              strings.torrentDetailSwarm(details.peers, details.peersTotal),
            ),
            if (details.isPrivate case final isPrivate?)
              (
                isPrivate ? Icons.lock_outline : Icons.public,
                strings.torrentDetailKind,
                isPrivate
                    ? strings.torrentDetailPrivate
                    : strings.torrentDetailPublic,
              ),
          ];
          return LayoutBuilder(
            builder: (context, constraints) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: screenMargin(constraints.maxWidth),
                vertical: 8,
              ),
              children: [
                header,
                _Section(
                  tone: colors.downloading,
                  title: strings.torrentDetailSectionTransfer,
                  rows: transfer,
                ),
                _Section(
                  tone: colors.unmonitored,
                  title: strings.torrentDetailSectionDates,
                  rows: dates,
                ),
                _Section(
                  tone: colors.downloaded,
                  title: strings.torrentDetailSectionSwarm,
                  rows: swarm,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(strings.torrentDetailHidden),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.tone, required this.title, required this.rows});

  final StateTone tone;

  final String title;

  final List<Row3> rows;

  @override
  Widget build(BuildContext context) {
    final spoken = [
      title,
      for (final (_, label, value) in rows) '$label: $value',
    ].join('. ');
    return ToneCard(
      tone: tone,
      spoken: spoken,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(color: tone.onContainer),
          ),
          for (final (icon, label, value) in rows)
            LabelledValue(icon: icon, label: label, value: value, tone: tone),
        ],
      ),
    );
  }
}

class FilesTab extends ConsumerStatefulWidget {
  const FilesTab({required this.partKey, required this.header, super.key});

  final PartKey partKey;

  final Widget header;

  @override
  ConsumerState<FilesTab> createState() => _FilesTabState();
}

class _FilesTabState extends ConsumerState<FilesTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final partKey = widget.partKey;
    final header = widget.header;
    final strings = QbittorrentLocalizations.of(context);
    final controller = ref.read(torrentFilesProvider(partKey).notifier);
    return RefreshIndicator(
      onRefresh: () async {
        final ok = await controller.reload();
        if (context.mounted) VisiblePoller.restart(context, ok: ok);
      },
      child: StateScaffold<List<TorrentFile>>(
        state: ref.watch(torrentFilesProvider(partKey)),
        onRetry: controller.reload,
        itemId: partKey.hash,
        isEmpty: (files) => files.isEmpty,
        emptyMessage: strings.torrentFilesEmpty,
        builder: (context, files, {required isStale}) {
          final total = files.fold<int>(0, (sum, file) => sum + file.size);
          return LayoutBuilder(
            builder: (context, constraints) => ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: screenMargin(constraints.maxWidth),
                vertical: 8,
              ),
              itemCount: files.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      header,
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          strings.torrentFilesSummary(
                            files.length,
                            formatBytes(context, total),
                          ),
                        ),
                      ),
                    ],
                  );
                }
                return FileRow(files[index - 1]);
              },
            ),
          );
        },
      ),
    );
  }
}

class FileRow extends StatelessWidget {
  const FileRow(this.file, {super.key});

  final TorrentFile file;

  @override
  Widget build(BuildContext context) {
    final strings = QbittorrentLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = ItemStateColors.ofContext(context);
    final skipped = file.priority == FilePriority.skipped;
    final tone = skipped
        ? colors.unmonitored
        : file.done
        ? colors.downloaded
        : colors.downloading;
    final (priorityIcon, priorityWord) = switch (file.priority) {
      FilePriority.skipped => (Icons.block, strings.torrentFilePrioritySkipped),
      FilePriority.normal => (
        Icons.drag_handle,
        strings.torrentFilePriorityNormal,
      ),
      FilePriority.high => (
        Icons.arrow_upward,
        strings.torrentFilePriorityHigh,
      ),
      FilePriority.maximal => (
        Icons.keyboard_double_arrow_up,
        strings.torrentFilePriorityMaximal,
      ),
      FilePriority.mixed => (
        Icons.unfold_more,
        strings.torrentFilePriorityMixed,
      ),
      FilePriority.unknown => (
        Icons.help_outline,
        strings.torrentFilePriorityUnknown,
      ),
    };
    final name =
        serverText(file.name) ?? strings.torrentFileUntitled(file.index + 1);
    final percent = strings.torrentPercent((file.progress * 100).floor());
    final size = formatBytes(context, file.size);
    final priority = strings.torrentFilePriorityLabel(priorityWord);
    final onTone = theme.textTheme.bodyMedium?.copyWith(
      color: tone.onContainer,
    );
    return ToneCard(
      tone: tone,
      spoken: strings.torrentFileRowLabel(
        name,
        priority,
        file.done ? strings.torrentFileDone : percent,
        size,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            name,
            style: theme.textTheme.titleSmall?.copyWith(
              color: tone.onContainer,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(
                  child: LinearProgressIndicator(
                    value: file.progress,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                    color: tone.accent,
                    backgroundColor: tone.onContainer.withValues(alpha: 0.25),
                  ),
                ),
                const SizedBox(width: 8),
                Text(percent, style: onTone),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                ToneFact(icon: Icons.straighten, text: size, tone: tone),
                ToneFact(icon: priorityIcon, text: priority, tone: tone),
                if (file.done)
                  ToneFact(
                    icon: Icons.check_circle,
                    text: strings.torrentFileDone,
                    tone: tone,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TrackersTab extends ConsumerStatefulWidget {
  const TrackersTab({required this.partKey, required this.header, super.key});

  final PartKey partKey;

  final Widget header;

  @override
  ConsumerState<TrackersTab> createState() => _TrackersTabState();
}

class _TrackersTabState extends ConsumerState<TrackersTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final partKey = widget.partKey;
    final header = widget.header;
    final strings = QbittorrentLocalizations.of(context);
    final controller = ref.read(torrentTrackersProvider(partKey).notifier);
    return RefreshIndicator(
      onRefresh: () async {
        final ok = await controller.reload();
        if (context.mounted) VisiblePoller.restart(context, ok: ok);
      },
      child: StateScaffold<List<TorrentTracker>>(
        state: ref.watch(torrentTrackersProvider(partKey)),
        onRetry: controller.reload,
        itemId: partKey.hash,
        isEmpty: (trackers) => trackers.isEmpty,
        emptyMessage: strings.torrentTrackersEmpty,
        builder: (context, trackers, {required isStale}) => LayoutBuilder(
          builder: (context, constraints) => ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.symmetric(
              horizontal: screenMargin(constraints.maxWidth),
              vertical: 8,
            ),
            itemCount: trackers.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    header,
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(strings.torrentTrackersNote),
                    ),
                  ],
                );
              }
              return TrackerRow(trackers[index - 1], number: index);
            },
          ),
        ),
      ),
    );
  }
}

class TrackerRow extends StatelessWidget {
  const TrackerRow(this.tracker, {required this.number, super.key});

  final TorrentTracker tracker;

  final int number;

  @override
  Widget build(BuildContext context) {
    final strings = QbittorrentLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = ItemStateColors.ofContext(context);
    final (icon, tone, word) = switch (tracker.status) {
      TrackerStatus.working => (
        Icons.check_circle,
        colors.downloaded,
        strings.torrentTrackerWorking,
      ),
      TrackerStatus.updating => (
        Icons.sync,
        colors.downloading,
        strings.torrentTrackerUpdating,
      ),
      TrackerStatus.notContacted => (
        Icons.hourglass_empty,
        colors.unmonitored,
        strings.torrentTrackerNotContacted,
      ),
      TrackerStatus.notWorking => (
        Icons.error_outline,
        colors.missing,
        strings.torrentTrackerNotWorking,
      ),
      TrackerStatus.disabled => (
        Icons.block,
        colors.unmonitored,
        strings.torrentTrackerDisabled,
      ),
    };
    final name = switch (tracker.kind) {
      TrackerKind.dht => strings.torrentTrackerDht,
      TrackerKind.pex => strings.torrentTrackerPex,
      TrackerKind.lsd => strings.torrentTrackerLsd,
      TrackerKind.server =>
        serverText(tracker.host) ?? strings.torrentTrackerHidden(number),
    };
    final tier = tracker.tier;
    final facts = <(IconData, String)>[
      if (tier != null)
        (Icons.layers_outlined, strings.torrentTrackerTier(tier)),
      if (tracker.peers case final value?)
        (Icons.groups_outlined, strings.torrentTrackerPeers(value)),
      if (tracker.seeds case final value?)
        (Icons.group_outlined, strings.torrentTrackerSeeds(value)),
      if (tracker.leeches case final value?)
        (Icons.south, strings.torrentTrackerLeeches(value)),
      if (tracker.downloaded case final value?)
        (Icons.download_done, strings.torrentTrackerDownloads(value)),
    ];
    final reason = serverText(tracker.message);
    final spoken = [
      for (final fact in facts) fact.$2,
      if (reason != null) strings.torrentTrackerMessage(reason),
    ].join(', ');
    return ToneCard(
      tone: tone,
      spoken: strings.torrentTrackerRowLabel(word, name, spoken),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StateBadge(tone: tone, icon: icon, word: word, announce: false),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: tone.onContainer,
                      ),
                    ),
                    Text(
                      word,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: tone.onContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (facts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  for (final (icon, text) in facts)
                    ToneFact(icon: icon, text: text, tone: tone),
                ],
              ),
            ),
          if (reason != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                strings.torrentTrackerMessage(reason),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: tone.onContainer,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
