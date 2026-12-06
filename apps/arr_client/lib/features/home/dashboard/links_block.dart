library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/navigation/destinations.dart';
import '../../../app/navigation/locations.dart';
import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../activity/queue/queue_controller.dart';
import '../../activity/queue/queue_watch.dart';
import '../../import_existing/import_controller.dart';
import '../../import_existing/import_text.dart';

class LinksBlock extends StatelessWidget {
  const LinksBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context) => QueueWatch(child: _Links(instanceId));
}

class _Links extends ConsumerWidget {
  const _Links(this.instanceId);

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final margin =
        ListTileTheme.of(context).contentPadding ??
        const EdgeInsets.symmetric(horizontal: 16);
    final importable = ref.watch(
      scopeProvider.select((scope) => importKind(scope, instanceId)),
    );
    final count = ref.watch(
      queueProvider.select(
        (state) => state.queue(instanceId)?.items?.length ?? 0,
      ),
    );
    return SliverToBoxAdapter(
      child: Padding(
        padding: margin.add(const EdgeInsets.symmetric(vertical: 8)),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: const Icon(Icons.search_off_outlined),
              label: Text(strings.dashboardMissingLink),
              onPressed: () => context.go(moreLocation(MoreEntry.wanted)),
            ),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: const Icon(Icons.downloading_outlined),
              label: Text(strings.dashboardDownloadingLink(count)),
              onPressed: () =>
                  context.go(activityLocation(ActivityTab.queue.name)),
            ),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: const Icon(Icons.insert_chart_outlined),
              label: Text(strings.statsTitle),
              onPressed: () => unawaited(
                context.push<void>(instanceStatisticsLocation(instanceId)),
              ),
            ),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: const Icon(Icons.monitor_heart_outlined),
              label: Text(strings.sysTitle),
              onPressed: () => unawaited(
                context.push<void>(instanceStatusLocation(instanceId)),
              ),
            ),
            if (importable != null)
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                icon: const Icon(Icons.playlist_add_outlined),
                label: Text(ImportText(strings, importable).link),
                onPressed: () => unawaited(
                  context.push<void>(instanceImportLocation(instanceId)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
