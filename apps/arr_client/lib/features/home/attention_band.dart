import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/destinations.dart';
import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../activity/queue/queue_view_controller.dart';
import 'attention_data.dart';
import 'home_body.dart';

const attentionRowLimit = 5;
const attentionCompactLimit = 2;
const attentionHoldFor = Duration(seconds: 8);

class AttentionBand extends ConsumerStatefulWidget {
  const AttentionBand({required this.instances, super.key});

  final List<Instance> instances;

  @override
  ConsumerState<AttentionBand> createState() => _AttentionBandState();
}

class _AttentionBandState extends ConsumerState<AttentionBand> {
  var _all = false;
  AttentionReport? _shown;
  var _ids = <String>{};
  Timer? _hold;
  var _expired = false;

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  void _release() {
    _hold?.cancel();
    _hold = null;
    _expired = false;
  }

  void _open(AttentionRow row) {
    final id = row.instanceId;
    switch (row.target) {
      case AttentionTarget.servicePage:
        if (id != null) context.go(serviceLocation(id));
      case AttentionTarget.signIn:
        if (id != null) context.go(editInstanceLocation(id));
      case AttentionTarget.queue:
        ref
            .read(queueViewProvider.notifier)
            .filter(const QueueFilter(statuses: {QueueStatusFilter.warning}));
        context.go(activityLocation(ActivityTab.queue.name));
      case AttentionTarget.requests:
        if (row.location case final location?) {
          unawaited(context.push<void>(location));
        }
    }
  }

  String _what(AppLocalizations strings, AttentionRow row) =>
      switch (row.kind) {
        AttentionKind.signedOut => strings.attentionSignedOut,
        AttentionKind.unreachable => strings.attentionUnreachable,
        AttentionKind.notRead => strings.attentionNotRead,
        AttentionKind.healthErrors => strings.attentionHealthErrors(row.count),
        AttentionKind.healthWarnings => strings.attentionHealthWarnings(
          row.count,
        ),
        AttentionKind.queue => strings.attentionQueue(row.count),
        AttentionKind.requests => strings.attentionRequests(row.count),
        AttentionKind.torrentErrors => strings.attentionTorrents(row.count),
      };

  IconData _icon(AttentionRow row) => switch (row.kind) {
    AttentionKind.signedOut => Icons.no_accounts_outlined,
    AttentionKind.unreachable => Icons.cloud_off_outlined,
    AttentionKind.notRead => Icons.sync_problem,
    AttentionKind.healthErrors => Icons.error,
    AttentionKind.healthWarnings => Icons.warning,
    AttentionKind.queue => Icons.report_problem_outlined,
    AttentionKind.requests => Icons.pending_actions,
    AttentionKind.torrentErrors => Icons.dangerous_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final states = ItemStateColors.ofContext(context);
    final inputs = attentionInputs(ref, widget.instances);
    final fresh = attentionReport(inputs);
    final ids = {for (final input in inputs) input.instanceId};
    final held = _shown;
    final holding =
        held != null &&
        held.settled &&
        !fresh.settled &&
        !fresh.hidden &&
        fresh.rows.isEmpty &&
        !_expired &&
        setEquals(ids, _ids);
    if (holding) {
      _hold ??= Timer(attentionHoldFor, () {
        _hold = null;
        if (!mounted) return;
        setState(() => _expired = true);
      });
    } else {
      _release();
      _shown = fresh;
      _ids = ids;
    }
    final report = _shown!;
    if (report.hidden) return const SizedBox.shrink();

    final compact = MediaQuery.textScalerOf(context).scale(10) / 10 >= 1.5;
    final limit = compact ? attentionCompactLimit : attentionRowLimit;
    final rows = report.rows;
    final shown = _all ? rows : rows.take(limit).toList();
    final left = rows.length - shown.length;
    final inOverview = ref.watch(homeViewProvider).value == HomeView.overview;

    final StateTone tone;
    final IconData icon;
    final String title;
    final String live;
    if (rows.isNotEmpty) {
      tone = rows.any((row) => row.severity == AttentionSeverity.error)
          ? states.missing
          : states.needsAttention;
      icon = Icons.priority_high;
      title = strings.attentionTitle;
      live = strings.attentionSummary(rows.length);
    } else if (report.checking) {
      tone = states.unmonitored;
      icon = Icons.sync;
      title = strings.attentionChecking;
      live = title;
    } else {
      tone = states.downloaded;
      icon = Icons.check_circle_outline;
      final at = report.readAt;
      title = at == null
          ? strings.attentionClear
          : strings.attentionClearAt(formatTime(context, at));
      live = strings.attentionClear;
    }

    final header = Row(
      children: [
        Icon(icon, color: tone.accent),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              color: tone.onContainer,
            ),
          ),
        ),
        if (rows.isNotEmpty)
          Text(
            '${rows.length}',
            style: theme.textTheme.titleMedium?.copyWith(
              color: tone.onContainer,
            ),
          ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: tone.container,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: tone.accent, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Semantics(
                container: true,
                header: true,
                liveRegion: !report.checking,
                label: live,
                child: ExcludeSemantics(child: header),
              ),
            ),
            for (final row in shown)
              _AttentionRow(
                key: ValueKey((row.kind, row.instanceId, row.names.join())),
                row: row,
                what: _what(strings, row),
                icon: _icon(row),
                onOpen: () => _open(row),
              ),
            if (left > 0)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () {
                    if (inOverview) {
                      setState(() => _all = true);
                    } else {
                      unawaited(
                        ref
                            .read(homeViewProvider.notifier)
                            .choose(HomeView.overview),
                      );
                    }
                  },
                  child: Text(strings.attentionMore(left)),
                ),
              )
            else if (_all && rows.length > limit)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => setState(() => _all = false),
                  child: Text(strings.attentionFewer),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AttentionRow extends ConsumerWidget {
  const _AttentionRow({
    required this.row,
    required this.what,
    required this.icon,
    required this.onOpen,
    super.key,
  });

  final AttentionRow row;
  final String what;
  final IconData icon;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final states = ItemStateColors.ofContext(context);
    final tone = row.severity == AttentionSeverity.error
        ? states.missing
        : states.needsAttention;
    final services = row.names.join(', ');
    final retry = row.kind == AttentionKind.unreachable;
    final signIn = row.kind == AttentionKind.signedOut;
    final checking =
        retry &&
        (ref.watch(scopeProvider)?.instance(row.instanceId ?? '')?.connection
            is ConnectionProbing);
    final open = Semantics(
      button: true,
      container: true,
      label: strings.attentionRowLabel(what, services),
      hint: strings.attentionRowHint,
      excludeSemantics: true,
      onTap: onOpen,
      child: InkWell(
        onTap: onOpen,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: tone.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        what,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: tone.onContainer,
                        ),
                      ),
                      Text(
                        services,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: tone.onContainer,
                        ),
                      ),
                      if (signIn)
                        Text(
                          strings.attentionFixSignIn,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: tone.onContainer,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!retry) return open;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        open,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 36),
            child: TextButton(
              onPressed: checking
                  ? null
                  : () => ref
                        .read(appServicesProvider)
                        .prober
                        .probe(row.instanceId!),
              child: Text(
                checking ? strings.checkingAgain : strings.tryAgain,
                style: TextStyle(color: tone.onContainer),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
