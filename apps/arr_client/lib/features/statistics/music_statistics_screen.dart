library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../home/home_section.dart';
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
    return CollectionStatisticsScreen(
      instanceId: instanceId,
      alsoRefresh: (ref) =>
          ref.read(statisticsAlbumTypesProvider(instanceId).notifier).reload(),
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
            profiles: named(ServerOptionKind.qualityProfile),
            tags: named(ServerOptionKind.tag),
            albumTypes: albumTypes?.firstOrNull?.value ?? const [],
            albumTypesState: homeServiceStates(
              context,
              albumTypes ?? const [],
              onRetry: (_) => unawaited(
                ref
                    .read(statisticsAlbumTypesProvider(instanceId).notifier)
                    .reload(),
              ),
            ),
          ),
        ];
      },
    );
  }
}
