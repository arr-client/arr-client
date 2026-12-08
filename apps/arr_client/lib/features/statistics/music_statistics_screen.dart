library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../home/home_section.dart';
import 'music_composition_block.dart';
import 'music_statistics_logic.dart';
import 'music_totals_block.dart';
import 'stat_links.dart';
import 'statistics_data.dart';

class MusicStatisticsScreen extends ConsumerWidget {
  const MusicStatisticsScreen({required this.instanceId, super.key});

  final String instanceId;

  Future<void> _refresh(WidgetRef ref) => Future.wait([
    ref.read(statisticsSeriesProvider(instanceId).notifier).reload(),
    ref.read(statisticsOptionsProvider(instanceId).notifier).reload(),
  ]);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final active = ref.watch(
      scopeProvider.select((scope) => scope?.instance(instanceId)),
    );
    final answers = ref.watch(statisticsSeriesProvider(instanceId));
    final options = ref.watch(statisticsOptionsProvider(instanceId));
    final theme = Theme.of(context);

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Semantics(
        header: true,
        child: Text(text, style: theme.textTheme.headlineSmall),
      ),
    );

    final library = answers?.firstOrNull?.value;
    final stats = library == null
        ? null
        : MusicStats.of(library.whereType<Artist>());
    final links =
        active != null && active.capabilities.contains(CapabilityKind.library)
        ? StatLinks.of(
            context: context,
            ref: ref,
            active: active,
            kind: MediaKind.artist,
          )
        : null;
    final names = options?.firstOrNull?.value ?? const <ServerOption>[];
    Map<int, String> named(ServerOptionKind kind) => {
      for (final option in names)
        if (option.kind == kind) option.id: option.label,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.statsTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.homeRefresh,
            onPressed: () => unawaited(_refresh(ref)),
          ),
        ],
      ),
      body: active == null
          ? Center(child: Text(strings.servicePageGone))
          : LayoutBuilder(
              builder: (context, constraints) {
                final margin = screenMargin(constraints.maxWidth);
                return RefreshIndicator(
                  onRefresh: () => _refresh(ref),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: margin),
                        child: Text(
                          active.instance.name,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      ListTileTheme.merge(
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: margin,
                        ),
                        child: Column(
                          children: homeServiceStates(
                            context,
                            answers ?? const [],
                            onRetry: (_) => unawaited(
                              ref
                                  .read(
                                    statisticsSeriesProvider(instanceId)
                                        .notifier,
                                  )
                                  .reload(),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: margin),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (stats != null) ...[
                              heading(strings.statsTotalsHeading),
                              if (stats.artistCount == 0)
                                Text(strings.statsEmptyLibraryMusic)
                              else ...[
                                MusicTotalsBlock(stats: stats, links: links),
                                const SizedBox(height: 16),
                                heading(strings.statsLibraryHeading),
                                MusicCompositionBlock(
                                  stats: stats,
                                  links: links,
                                  profiles: named(
                                    ServerOptionKind.qualityProfile,
                                  ),
                                  tags: named(ServerOptionKind.tag),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
