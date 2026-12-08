library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../statistics/music_statistics_logic.dart';
import '../../statistics/statistics_data.dart';
import '../home_section.dart';
import 'movie_stats_block.dart';

class MusicStatsBlock extends ConsumerWidget {
  const MusicStatsBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final provider = statisticsSeriesProvider(instanceId);
    final answers = ref.watch(provider);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final library = answers.first.value;
    return HomeSection(
      title: strings.musicDashStatsHeading,
      children: [
        ...homeServiceStates(
          context,
          answers,
          onRetry: (id) =>
              unawaited(ref.read(provider.notifier).reload(instanceId: id)),
        ),
        if (library != null)
          _Counts(stats: MusicStats.of(library.whereType<Artist>())),
      ],
    );
  }
}

class _Counts extends StatelessWidget {
  const _Counts({required this.stats});

  final MusicStats stats;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return CountGrid(
      tiles: [
        CountTile(
          icon: Icons.person_outline,
          label: strings.musicDashStatArtists,
          count: stats.artistCount,
        ),
        CountTile(
          icon: Icons.bookmark_outline,
          label: strings.movieDashStatMonitored,
          count: stats.monitoredArtists,
        ),
        CountTile(
          icon: Icons.album_outlined,
          label: strings.musicDashStatAlbums,
          count: stats.albumCount,
        ),
        CountTile(
          state: ItemState.downloaded,
          label: strings.musicDashStatOnDisk,
          count: stats.tracksOnDisk,
          detail: strings.movieDashStatOnDiskSize(
            formatBytes(context, stats.sizeOnDisk),
          ),
        ),
        CountTile(
          state: ItemState.missing,
          label: strings.musicDashStatMissing,
          count: stats.missingTracks,
        ),
        CountTile(
          state: ItemState.downloading,
          label: strings.movieDashStatDownloading,
          count: stats.downloading,
        ),
      ],
    );
  }
}
