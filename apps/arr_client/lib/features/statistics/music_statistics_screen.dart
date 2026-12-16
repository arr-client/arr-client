library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/service_answer.dart';
import '../home/home_section.dart';
import '../search/add/open_item.dart';
import 'collection_statistics_screen.dart';
import 'music_composition_block.dart';
import 'music_statistics_logic.dart';
import 'music_totals_block.dart';
import 'statistics_data.dart';

class MusicStatisticsScreen extends ConsumerWidget {
  const MusicStatisticsScreen({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final albumTypes = ref.watch(statisticsAlbumTypesProvider(instanceId));
    void retry() => unawaited(
      ref
          .read(statisticsAlbumTypesProvider(instanceId).notifier)
          .reload(retry: true),
    );
    return CollectionStatisticsScreen(
      instanceId: instanceId,
      alsoRefresh: (ref) => ref
          .read(statisticsAlbumTypesProvider(instanceId).notifier)
          .reload(retry: true),
      kind: MediaKind.artist,
      empty: strings.statsEmptyLibraryMusic,
      content: (library, links, named) {
        final stats = MusicStats.of(library.whereType<Artist>());
        if (stats.artistCount == 0) return null;
        return [
          MusicTotalsBlock(stats: stats, links: links),
          const SizedBox(height: 16),
          CollectionHeading(strings.statsLibraryHeading),
          MusicCompositionBlock(
            stats: stats,
            links: links,
            openArtist: links == null
                ? null
                : (gap) {
                    final active = ref
                        .read(scopeProvider)
                        ?.instance(instanceId);
                    final location = itemLocation(active, gap.ref, gap.title);
                    if (location != null) {
                      unawaited(context.push<void>(location));
                    }
                  },
            profiles: named(ServerOptionKind.qualityProfile),
            tags: named(ServerOptionKind.tag),
            albumTypes: albumTypes?.firstOrNull?.value ?? const [],
            albumTypesState: [
              for (final answer
                  in albumTypes ?? const <ServiceAnswer<AlbumTypeCount>>[])
                if (answer.failure != null && answer.value == null)
                  AlbumTypesFailure(
                    key: ValueKey(answer.instanceId),
                    name: answer.name,
                    failure: answer.failure!,
                    onRetry: retry,
                  )
                else
                  ...homeServiceStates(context, [
                    answer,
                  ], onRetry: (_) => retry()),
            ],
          ),
        ];
      },
    );
  }
}
