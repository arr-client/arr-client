library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../activity/queue/queue_watch.dart';
import '../coming_data.dart';
import '../coming_rail.dart';
import '../home_section.dart';
import 'client_board_data.dart';
import 'client_board_poll.dart';
import 'movie_stats_block.dart';
import 'speed_graph.dart';

List<Widget> clientDashboard(String instanceId) => [
  ClientArriving(instanceId: instanceId),
  ClientBlock(instanceId: instanceId),
];

class ClientArriving extends ConsumerWidget {
  const ClientArriving({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SliverToBoxAdapter(
    child: QueueWatch(child: _Arriving(instanceId: instanceId)),
  );
}

class _Arriving extends ConsumerWidget {
  const _Arriving({required this.instanceId});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final titles = ref.watch(clientComingProvider(instanceId)).titles;
    if (titles.isNotEmpty) return ComingRail(clientId: instanceId);
    final downloading = ref
        .watch(clientBoardProvider(instanceId))
        ?.firstOrNull
        ?.value
        ?.firstOrNull
        ?.downloading;
    if (downloading == null || downloading == 0) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: HomeNote(strings.clientBoardArriving(downloading)),
    );
  }
}

class ClientBlock extends ConsumerWidget {
  const ClientBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final provider = clientBoardProvider(instanceId);
    final answers = ref.watch(provider);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final summary = answers.first.value?.firstOrNull;
    return ClientBoardPoll(
      instanceId: instanceId,
      child: HomeSection(
        title: strings.clientBoardHeading,
        children: [
          ...homeServiceStates(
            context,
            answers,
            onRetry: (id) =>
                unawaited(ref.read(provider.notifier).reload(instanceId: id)),
          ),
          if (summary != null) _Counts(summary: summary),
          if (summary != null) SpeedGraph(instanceId: instanceId),
        ],
      ),
    );
  }
}

class _Counts extends StatelessWidget {
  const _Counts({required this.summary});

  final ClientSummary summary;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final locale = Localizations.localeOf(context).toString();
    final (headline, details) = _facts(context, strings, colors, locale);
    final folded = [
      CountGrid(tiles: headline),
      if (details.isNotEmpty) _ClientDetails(tiles: details),
    ];
    if (summary.total == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [HomeNote(strings.clientBoardEmpty), ...folded],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CountGrid(
          tiles: [
            CountTile(
              state: ItemState.downloading,
              label: strings.clientBoardDownloading,
              count: summary.downloading,
            ),
            CountTile(
              state: ItemState.downloaded,
              label: strings.clientBoardCompleted,
              count: summary.completed,
            ),
            CountTile(
              state: summary.stalled > 0 ? ItemState.needsAttention : null,
              icon: Icons.hourglass_empty,
              label: strings.clientBoardStalled,
              count: summary.stalled,
            ),
            CountTile(
              state: summary.paused > 0 ? ItemState.needsAttention : null,
              icon: Icons.pause_circle_outline,
              label: strings.clientBoardPaused,
              count: summary.paused,
            ),
            CountTile(
              state: summary.errored > 0
                  ? ItemState.missing
                  : ItemState.downloaded,
              icon: summary.errored > 0
                  ? Icons.error_outline
                  : Icons.check_circle_outline,
              label: strings.clientBoardErrored,
              count: summary.errored,
            ),
          ],
        ),
        ...folded,
      ],
    );
  }

  (List<Widget>, List<Widget>) _facts(
    BuildContext context,
    AppLocalizations strings,
    ItemStateColors colors,
    String locale,
  ) {
    final connection = summary.connection;
    final down = summary.allTimeDownloaded;
    final up = summary.allTimeUploaded;
    final ratio = summary.ratio;
    final free = summary.freeSpace;
    final connectionFact = connection == ClientConnection.unknown
        ? null
        : _Fact(
            key: const ValueKey('client-connection'),
            tone: connection == ClientConnection.connected
                ? colors.downloaded
                : colors.needsAttention,
            icon: switch (connection) {
              ClientConnection.connected => Icons.link,
              ClientConnection.firewalled => Icons.shield_outlined,
              _ => Icons.link_off,
            },
            text: switch (connection) {
              ClientConnection.connected => strings.clientBoardConnected,
              ClientConnection.firewalled => strings.clientBoardFirewalled,
              _ => strings.clientBoardDisconnected,
            },
          );
    final spaceFact = free == null
        ? null
        : _Fact(
            key: const ValueKey('client-space'),
            tone: summary.lowSpace ? colors.needsAttention : colors.downloaded,
            icon: summary.lowSpace
                ? Icons.warning_amber_outlined
                : Icons.storage,
            text: summary.lowSpace
                ? strings.clientBoardFreeSpaceLow(formatBytes(context, free))
                : strings.clientBoardFreeSpace(formatBytes(context, free)),
          );
    final headline = [
      _Fact(
        key: const ValueKey('client-down-speed'),
        tone: colors.downloading,
        icon: Icons.arrow_downward,
        text: strings.clientBoardDownSpeed(
          formatSpeed(context, summary.downSpeed),
        ),
      ),
      _Fact(
        key: const ValueKey('client-up-speed'),
        tone: colors.downloaded,
        icon: Icons.arrow_upward,
        text: strings.clientBoardUpSpeed(formatSpeed(context, summary.upSpeed)),
      ),
      if (connection != ClientConnection.connected) ?connectionFact,
      if (summary.lowSpace) ?spaceFact,
    ];
    final details = [
      if (connection == ClientConnection.connected) ?connectionFact,
      if (!summary.lowSpace) ?spaceFact,
      if (summary.downLimit != null)
        _Fact(
          key: const ValueKey('client-down-limit'),
          icon: Icons.arrow_downward,
          text: strings.clientBoardLimit(
            formatSpeed(context, summary.downLimit!),
          ),
        ),
      if (summary.upLimit != null)
        _Fact(
          key: const ValueKey('client-up-limit'),
          icon: Icons.arrow_upward,
          text: strings.clientBoardLimit(
            formatSpeed(context, summary.upLimit!),
          ),
        ),
      if (down != null && up != null)
        _Fact(
          key: const ValueKey('client-all-time'),
          icon: Icons.swap_vert,
          text: strings.clientBoardAllTime(
            formatBytes(context, down),
            formatBytes(context, up),
          ),
        ),
      if (ratio != null)
        _Fact(
          key: const ValueKey('client-ratio'),
          icon: Icons.balance,
          text: strings.clientBoardRatio(
            NumberFormat.decimalPatternDigits(
              locale: locale,
              decimalDigits: 2,
            ).format(ratio),
          ),
        ),
    ];
    return (headline, details);
  }
}

class _ClientDetails extends StatefulWidget {
  const _ClientDetails({required this.tiles});

  final List<Widget> tiles;

  @override
  State<_ClientDetails> createState() => _ClientDetailsState();
}

class _ClientDetailsState extends State<_ClientDetails> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final cinema = CinemaColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          expanded: _open,
          child: ListTile(
            key: const ValueKey('client-details'),
            minTileHeight: 48,
            title: SectionHeading(strings.clientBoardDetails),
            trailing: ExcludeSemantics(
              child: Icon(
                _open ? Icons.expand_less : Icons.expand_more,
                color: cinema.textDim,
              ),
            ),
            onTap: () => setState(() => _open = !_open),
          ),
        ),
        if (_open) CountGrid(tiles: widget.tiles),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text, this.tone, super.key});

  final IconData icon;
  final String text;
  final StateTone? tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background =
        tone?.container ?? theme.colorScheme.surfaceContainerHigh;
    final accent = tone?.accent ?? theme.colorScheme.onSurfaceVariant;
    final foreground = tone?.onContainer ?? theme.colorScheme.onSurface;
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    icon,
                    size: MediaQuery.textScalerOf(context).scale(20),
                    color: accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(text, style: TextStyle(color: foreground)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
