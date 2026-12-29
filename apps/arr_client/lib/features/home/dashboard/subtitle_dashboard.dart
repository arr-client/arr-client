library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../home_section.dart';
import 'movie_stats_block.dart';
import 'subtitle_board_data.dart';
import 'subtitle_providers_block.dart';
import 'subtitle_waiting_rail.dart';

List<Widget> subtitleDashboard(String instanceId) => [
  SubtitleWaitingRail(instanceId: instanceId),
  SubtitlesBlock(instanceId: instanceId),
  SubtitleProvidersBlock(instanceId: instanceId),
];

class SubtitlesBlock extends ConsumerWidget {
  const SubtitlesBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final provider = subtitleBoardProvider(instanceId);
    final answers = ref.watch(provider);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final summary = answers.first.value?.firstOrNull;
    return HomeSection(
      title: strings.subtitleBoardHeading,
      children: [
        ...homeServiceStates(
          context,
          answers,
          onRetry: (id) {
            unawaited(ref.read(provider.notifier).reload(instanceId: id));
            unawaited(
              ref
                  .read(subtitleWaitingProvider(instanceId).notifier)
                  .reload(instanceId: id),
            );
          },
        ),
        if (summary != null) _Counts(summary: summary),
      ],
    );
  }
}

class _Counts extends StatelessWidget {
  const _Counts({required this.summary});

  final SubtitleSummary summary;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final movies = summary.wantedMovies;
    final episodes = summary.wantedEpisodes;
    final companions = summary.companions;
    return CountGrid(
      tiles: [
        if (movies != null)
          CountTile(
            state: movies > 0 ? ItemState.missing : ItemState.downloaded,
            label: strings.subtitleBoardMovies,
            count: movies,
          ),
        if (episodes != null)
          CountTile(
            state: episodes > 0 ? ItemState.missing : ItemState.downloaded,
            label: strings.subtitleBoardEpisodes,
            count: episodes,
          ),
        if (companions != null) ...[
          _Companion(
            key: const ValueKey('companion-series'),
            text: switch (companions.seriesVersion) {
              final version? => strings.subtitleBoardSeries(version),
              null => strings.subtitleBoardSeriesOff,
            },
            connected: companions.seriesVersion != null,
          ),
          _Companion(
            key: const ValueKey('companion-movie'),
            text: switch (companions.movieVersion) {
              final version? => strings.subtitleBoardMovie(version),
              null => strings.subtitleBoardMovieOff,
            },
            connected: companions.movieVersion != null,
          ),
        ],
      ],
    );
  }
}

class _Companion extends StatelessWidget {
  const _Companion({required this.text, required this.connected, super.key});

  final String text;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    final tone = (connected ? ItemState.downloaded : ItemState.needsAttention)
        .tone(context);
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tone.container,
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
                    connected ? Icons.link : Icons.link_off,
                    size: MediaQuery.textScalerOf(context).scale(20),
                    color: tone.accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(text, style: TextStyle(color: tone.onContainer)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
