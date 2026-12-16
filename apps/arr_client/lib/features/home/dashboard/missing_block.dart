library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/navigation/destinations.dart';
import '../../../app/navigation/locations.dart';
import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../artwork/row_thumbnail.dart';
import '../../calendar/calendar_tiles.dart';
import '../../calendar/today.dart';
import '../../wanted/wanted_search.dart';
import '../../wanted/wanted_tile.dart';
import '../home_section.dart';
import 'dashboard_card.dart';
import 'dashboard_logic.dart';
import 'missing_shelf_data.dart';

const _cellWidth = 220.0;

class MissingBlock extends ConsumerWidget {
  const MissingBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final provider = missingShelfProvider(instanceId);
    final answers = ref.watch(provider);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final now = ref.read(clockProvider)();
    final shelves = [for (final answer in answers) ...?answer.value];
    final episodes = missingShelf([
      for (final shelf in shelves) ...shelf.items,
    ], now);
    final failed = answers.any((answer) => answer.failure != null);
    if (episodes.isEmpty && !failed) return const SliverToBoxAdapter();
    final total = shelves.fold(0, (sum, shelf) => sum + shelf.total);

    return HomeSection(
      title: strings.dashboardMissingTitle,
      children: [
        ...homeServiceStates(
          context,
          answers,
          onRetry: (id) =>
              unawaited(ref.read(provider.notifier).reload(instanceId: id)),
        ),
        if (episodes.isNotEmpty) ...[
          HomeNote(
            strings.dashboardMissingCount(
              total < episodes.length ? episodes.length : total,
            ),
          ),
          DashboardRail(
            children: [
              for (final episode in episodes)
                _MissingCell(
                  key: ValueKey(episode.ref),
                  instanceId: instanceId,
                  episode: episode,
                ),
            ],
          ),
          HomeSectionLink(
            label: strings.dashboardMissingSeeAll,
            onPressed: () => context.go(moreLocation(MoreEntry.wanted)),
          ),
        ],
      ],
    );
  }
}

class _MissingCell extends ConsumerWidget {
  const _MissingCell({
    required this.instanceId,
    required this.episode,
    super.key,
  });

  final String instanceId;
  final Episode episode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final now = ref.read(clockProvider)();
    const state = ItemState.missing;
    final aired = episode.airDateUtc!;
    final series = episode.parentTitle ?? episode.title;
    final number = episodeNumbering(
      context,
      episode,
      strings.wantedEpisodeNumber(
        '${episode.seasonNumber}'.padLeft(2, '0'),
        '${episode.episodeNumber}'.padLeft(2, '0'),
      ),
    );
    final name = wantedItemName(context, strings, episode);
    final when = strings.dashboardMissingAired(
      formatCompactWhen(context, aired, now: now, withTime: false),
    );
    final spoken = strings.dashboardMissingAired(formatDay(context, aired));
    final instance = ref.watch(
      scopeProvider.select((scope) => scope?.instance(instanceId)),
    );
    final sending = ref.watch(
      wantedSearchesProvider.select((busy) => busy.contains(instanceId)),
    );
    final canSearch =
        instance != null && searchable(instance, [episode]).isNotEmpty;
    final VoidCallback? onSearch = !canSearch || sending
        ? null
        : () => unawaited(
            searchWanted(
              context,
              ref,
              [
                (instance: instance, items: [episode]),
              ],
              onRefresh: (id) => unawaited(
                ref
                    .read(missingShelfProvider(instanceId).notifier)
                    .reload(instanceId: id),
              ),
            ),
          );
    return SizedBox(
      width: _cellWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StateCard(
            tone: state.tone(context),
            width: _cellWidth,
            label: strings.dashboardCardLabel(
              '$series, $number',
              spoken,
              state.stateLabel(ui),
            ),
            onTap: () => openItem(context, ref, episode.ref, series),
            title: series,
            subtitle: number,
            when: when,
            thumbnail: EpisodeThumbnail(
              instanceId: instanceId,
              images: episode.images,
              title: series,
              width: _cellWidth - StateAccent.barWidth,
            ),
            badge: StateBadge.item(context, state, announce: false),
            word: const ItemStateLine(state),
          ),
          if (canSearch)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Semantics(
                button: true,
                enabled: onSearch != null,
                label: sending
                    ? strings.dashboardMissingSearching
                    : strings.wantedSearchItem(name),
                excludeSemantics: true,
                onTap: onSearch,
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  icon: const Icon(Icons.search),
                  label: Text(
                    sending
                        ? strings.dashboardMissingSearching
                        : strings.dashboardMissingSearch,
                  ),
                  onPressed: onSearch,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
