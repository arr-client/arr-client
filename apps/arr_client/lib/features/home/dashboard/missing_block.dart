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
    final cards = missingShelf([
      for (final shelf in shelves) ...shelf.items,
    ], now);
    final failed = answers.any((answer) => answer.failure != null);
    if (cards.isEmpty && !failed) return const SliverToBoxAdapter();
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
        if (cards.isNotEmpty) ...[
          HomeNote(
            strings.dashboardMissingCount(
              total < cards.length ? cards.length : total,
            ),
          ),
          DashboardRail(
            children: [
              for (final item in cards)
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

class _Face {
  const _Face({
    required this.title,
    required this.label,
    required this.thumbnail,
    this.subtitle,
    this.when,
    this.spoken,
  });

  final String title;
  final String label;
  final Widget thumbnail;
  final String? subtitle;
  final String? when;
  final String? spoken;
}

_Face _episodeFace(
  BuildContext context,
  AppLocalizations strings,
  Episode episode,
  DateTime now,
  String instanceId,
  double art,
) {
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
  return _Face(
    title: series,
    label: '$series, $number',
    subtitle: number,
    when: strings.dashboardMissingAired(
      formatCompactWhen(context, aired, now: now, withTime: false),
    ),
    spoken: strings.dashboardMissingAired(formatDay(context, aired)),
    thumbnail: EpisodeThumbnail(
      instanceId: instanceId,
      images: episode.images,
      title: series,
      width: art,
    ),
  );
}

_Face _bookFace(
  AppLocalizations strings,
  Book book,
  String name,
  String instanceId,
  double art,
) {
  final year = book.releaseDate?.year ?? book.year;
  return _Face(
    title: name,
    label: name,
    subtitle: book.seriesTitle,
    when: year == null ? null : strings.dashboardMissingReleased('$year'),
    thumbnail: PosterThumbnail(
      instanceId: instanceId,
      kind: MediaKind.book,
      images: book.images,
      title: name,
      width: art,
    ),
  );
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
    final width = item is Book ? _bookCellWidth : _cellWidth;
    final art = width - StateAccent.barWidth;
    final face = switch (item) {
      final Book book => _bookFace(strings, book, name, instanceId, art),
      final Episode episode => _episodeFace(
        context,
        strings,
        episode,
        now,
        instanceId,
        art,
      ),
      _ => _Face(title: name, label: name, thumbnail: const SizedBox.shrink()),
    };
    final label = face.when == null
        ? '${face.label}, ${state.stateLabel(ui)}'
        : strings.dashboardCardLabel(
            face.label,
            face.spoken ?? face.when!,
            state.stateLabel(ui),
          );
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
            label: label,
            onTap: () => openItem(context, ref, item.ref, face.title),
            title: face.title,
            subtitle: face.subtitle,
            when: face.when,
            thumbnail: face.thumbnail,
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
