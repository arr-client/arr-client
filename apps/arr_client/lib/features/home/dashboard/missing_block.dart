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

const _bookCellWidth = 180.0;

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
    final items = missingShelf([
      for (final shelf in shelves) ...shelf.items,
    ], now);
    final failed = answers.any((answer) => answer.failure != null);
    if (items.isEmpty && !failed) return const SliverToBoxAdapter();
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
        if (items.isNotEmpty) ...[
          HomeNote(
            items.first is Movie
                ? strings.dashboardMissingWantedCount(
                    total < items.length ? items.length : total,
                  )
                : strings.dashboardMissingCount(
                    total < items.length ? items.length : total,
                  ),
          ),
          DashboardRail(
            children: [
              for (final item in items)
                _MissingCell(
                  key: ValueKey(item.ref),
                  instanceId: instanceId,
                  item: item,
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
  const _MissingCell({required this.instanceId, required this.item, super.key});

  final String instanceId;
  final LibraryItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final now = ref.read(clockProvider)();
    const state = ItemState.missing;
    final name = wantedItemName(context, strings, item);
    final width = item is Book || item is Movie ? _bookCellWidth : _cellWidth;
    final String title;
    final String? subtitle;
    final String? when;
    final String spoken;
    final Widget thumbnail;
    switch (item) {
      case final Episode episode:
        final aired = episode.airDateUtc!;
        title = episode.parentTitle ?? episode.title;
        subtitle = episodeNumbering(
          context,
          episode,
          strings.wantedEpisodeNumber(
            '${episode.seasonNumber}'.padLeft(2, '0'),
            '${episode.episodeNumber}'.padLeft(2, '0'),
          ),
        );
        when = strings.dashboardMissingAired(
          formatCompactWhen(context, aired, now: now, withTime: false),
        );
        spoken = strings.dashboardMissingAired(formatDay(context, aired));
        thumbnail = EpisodeThumbnail(
          instanceId: instanceId,
          images: item.images,
          title: title,
          width: _cellWidth - StateAccent.barWidth,
        );
      case final Album album:
        final year = album.releaseDate?.year ?? album.year;
        title = name;
        subtitle = strings.dashboardMissingTracks(
          album.trackFileCount,
          album.trackCount,
        );
        when = year == null ? null : strings.dashboardMissingReleased(year);
        spoken = [?when, subtitle].join(', ');
        thumbnail = CoverThumbnail(
          instanceId: instanceId,
          images: item.images,
          width: _cellWidth - StateAccent.barWidth,
        );
      case final Book book:
        final year = book.releaseDate?.year ?? book.year;
        title = name;
        subtitle = book.seriesTitle;
        when = year == null ? null : strings.dashboardMissingReleased(year);
        spoken = [?when, ?subtitle].join(', ');
        thumbnail = PosterThumbnail(
          instanceId: instanceId,
          kind: MediaKind.book,
          images: item.images,
          title: name,
          width: width - StateAccent.barWidth,
        );
      case final Movie movie:
        final year = movieReleaseDate(movie)?.year ?? movie.year;
        title = movie.year == null
            ? name
            : strings.dashboardMissingTitleYear(name, movie.year!);
        subtitle = null;
        when = year == null ? null : strings.dashboardMissingReleased(year);
        spoken = when ?? '';
        thumbnail = PosterThumbnail(
          instanceId: instanceId,
          kind: MediaKind.movie,
          images: item.images,
          title: name,
          width: width - StateAccent.barWidth,
        );
      default:
        throw StateError('Not a missing shelf item');
    }
    final instance = ref.watch(
      scopeProvider.select((scope) => scope?.instance(instanceId)),
    );
    final sending = ref.watch(
      wantedSearchesProvider.select((busy) => busy.contains(instanceId)),
    );
    final canSearch =
        instance != null && searchable(instance, [item]).isNotEmpty;
    final VoidCallback? onSearch = !canSearch || sending
        ? null
        : () => unawaited(
            searchWanted(
              context,
              ref,
              [
                (instance: instance, items: [item]),
              ],
              onRefresh: (id) => unawaited(
                ref
                    .read(missingShelfProvider(instanceId).notifier)
                    .reload(instanceId: id),
              ),
            ),
          );
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StateCard(
            tone: state.tone(context),
            width: width,
            label: spoken.isEmpty
                ? '$title, ${state.stateLabel(ui)}'
                : strings.dashboardCardLabel(
                    item is Episode ? '$title, $subtitle' : title,
                    spoken,
                    state.stateLabel(ui),
                  ),
            onTap: () => openItem(context, ref, item.ref, title),
            title: title,
            subtitle: subtitle,
            when: when,
            thumbnail: thumbnail,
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
