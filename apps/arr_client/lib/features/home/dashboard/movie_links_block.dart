library;

import 'dart:async';

import 'package:core/core.dart';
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

class MovieLinksBlock extends StatelessWidget {
  const MovieLinksBlock({
    required this.instanceId,
    this.kind = MediaKind.movie,
    super.key,
  });

  final String instanceId;
  final MediaKind kind;

  @override
  Widget build(BuildContext context) =>
      QueueWatch(child: _Links(instanceId, kind));
}

class _Links extends ConsumerWidget {
  const _Links(this.instanceId, this.kind);

  final String instanceId;
  final MediaKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final margin =
        ListTileTheme.of(context).contentPadding ??
        const EdgeInsets.symmetric(horizontal: 16);
    final count = ref.watch(
      queueProvider.select(
        (state) => state.queue(instanceId)?.items?.length ?? 0,
      ),
    );
    final importable = ref.watch(
      scopeProvider.select((scope) => importKind(scope, instanceId)),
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
              label: Text(switch (kind) {
                MediaKind.album => strings.musicDashMissingLink,
                MediaKind.book => strings.bookDashMissingLink,
                _ => strings.movieDashMissingLink,
              }),
              onPressed: () => context.go(moreLocation(MoreEntry.wanted)),
            ),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: const Icon(Icons.downloading_outlined),
              label: Text(strings.dashboardDownloadingLink(count)),
              onPressed: () =>
                  context.go(activityLocation(ActivityTab.queue.name)),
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
