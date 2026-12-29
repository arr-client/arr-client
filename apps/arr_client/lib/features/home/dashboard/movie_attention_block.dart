library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/navigation/locations.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../activity/queue/queue_controller.dart';
import '../../activity/queue/queue_labels.dart';
import '../../activity/queue/queue_watch.dart';
import '../../calendar/service_answer.dart';
import '../home_data.dart';
import '../home_section.dart';
import 'movie_logic.dart';

class MovieAttentionBlock extends StatelessWidget {
  const MovieAttentionBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context) =>
      QueueWatch(child: _Attention(instanceId));
}

class _Attention extends ConsumerWidget {
  const _Attention(this.instanceId);

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final queue = ref.watch(
      queueProvider.select((state) => state.queue(instanceId)),
    );
    final health = ref.watch(healthProvider)?.forInstance(instanceId);
    final stuck = needingAttention([...?queue?.items]);
    final errors = healthErrors([
      for (final answer in health ?? <ServiceAnswer<HealthIssue>>[])
        ...?answer.value,
    ]);
    if (stuck.isEmpty && errors == 0) return const SliverToBoxAdapter();
    return HomeSection(
      title: strings.movieDashAttention,
      children: [
        for (final item in stuck)
          _StuckRow(key: ValueKey(item.id), instanceId: instanceId, item: item),
        if (errors > 0)
          StateAccent(
            state: ItemState.missing,
            child: ListTile(
              minTileHeight: 48,
              leading: Icon(
                ItemState.missing.stateIcon,
                color: ItemState.missing.tone(context).accent,
              ),
              title: Text(strings.movieDashHealthErrors(errors)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => unawaited(
                context.push<void>(instanceStatusLocation(instanceId)),
              ),
            ),
          ),
      ],
    );
  }
}

class _StuckRow extends StatelessWidget {
  const _StuckRow({required this.instanceId, required this.item, super.key});

  final String instanceId;
  final QueueItem item;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final state = queueItemState(item);
    return StateAccent(
      state: state,
      child: ListTile(
        minTileHeight: 48,
        title: Text(queueName(strings, item)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              queueNeedsLook(item)
                  ? queueAttentionLine(strings, item)
                  : queueCalmState(strings, item),
            ),
            const SizedBox(height: 4),
            ItemStateLine(state),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => unawaited(
          context.push<void>(queueEntryLocation(instanceId, item.id)),
        ),
      ),
    );
  }
}
