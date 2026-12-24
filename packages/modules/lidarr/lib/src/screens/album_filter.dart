library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import '../models/library_record.dart';
import 'lidarr_sources.dart';

enum AlbumFilter { all, missing, monitored, unmonitored }

bool albumIsMissing(Album album, {required DateTime now}) {
  if (!album.monitored) return false;
  if (album.trackFileCount >= album.trackCount) return false;
  final released = album.releaseDate;
  return released == null || !releaseComesLater(released, now);
}

bool albumMatches(AlbumFilter filter, Album album, {required DateTime now}) =>
    switch (filter) {
      AlbumFilter.all => true,
      AlbumFilter.missing => albumIsMissing(album, now: now),
      AlbumFilter.monitored => album.monitored,
      AlbumFilter.unmonitored => !album.monitored,
    };

Map<AlbumFilter, int> albumFilterCounts(
  List<Album> albums, {
  required DateTime now,
}) => {
  for (final filter in AlbumFilter.values)
    filter: albums
        .where((album) => albumMatches(filter, album, now: now))
        .length,
};

final albumFilterProvider =
    NotifierProvider.family<
      AlbumFilterController,
      AlbumFilter,
      (LidarrSources, ItemRef)
    >(AlbumFilterController.new);

class AlbumFilterController extends Notifier<AlbumFilter> {
  AlbumFilterController(this.key);

  final (LidarrSources, ItemRef) key;

  @override
  AlbumFilter build() => AlbumFilter.all;

  void choose(AlbumFilter filter) => state = filter;
}

String albumFilterName(LidarrLocalizations strings, AlbumFilter filter) =>
    switch (filter) {
      AlbumFilter.all => strings.albumFilterAll,
      AlbumFilter.missing => strings.albumFilterMissing,
      AlbumFilter.monitored => strings.albumFilterMonitored,
      AlbumFilter.unmonitored => strings.albumFilterUnmonitored,
    };

String albumFilterEmpty(LidarrLocalizations strings, AlbumFilter filter) =>
    switch (filter) {
      AlbumFilter.all => strings.noAlbums,
      AlbumFilter.missing => strings.albumFilterNoneMissing,
      AlbumFilter.monitored => strings.albumFilterNoneMonitored,
      AlbumFilter.unmonitored => strings.albumFilterNoneUnmonitored,
    };

class AlbumFilterBar extends StatelessWidget {
  const AlbumFilterBar({
    required this.selected,
    required this.counts,
    required this.shown,
    required this.total,
    required this.isStale,
    required this.onChoose,
    super.key,
  });

  final AlbumFilter selected;

  final Map<AlbumFilter, int> counts;

  final int shown;

  final int total;

  final bool isStale;

  final ValueChanged<AlbumFilter> onChoose;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    final theme = Theme.of(context);
    final tone = ItemStateColors.ofContext(context).missing;
    final base = ChipTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: true,
            label: strings.albumFilterGroup,
            child: _Chips(
              children: [
                for (final filter in AlbumFilter.values)
                  _chip(
                    context,
                    strings,
                    filter,
                    filter == AlbumFilter.missing
                        ? base.copyWith(
                            backgroundColor: tone.container,
                            selectedColor: tone.container,
                            side: BorderSide(
                              color: tone.accent,
                              width: selected == filter ? 2.5 : 1,
                            ),
                            labelStyle: theme.textTheme.labelLarge?.copyWith(
                              color: tone.onContainer,
                              fontWeight: selected == filter
                                  ? FontWeight.bold
                                  : null,
                            ),
                          )
                        : base,
                    tone,
                  ),
              ],
            ),
          ),
          if (selected != AlbumFilter.all)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  isStale
                      ? strings.albumFilterCountStale(shown, total)
                      : strings.albumFilterCount(shown, total),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    LidarrLocalizations strings,
    AlbumFilter filter,
    ChipThemeData theme,
    StateTone tone,
  ) {
    final count = counts[filter] ?? 0;
    final name = albumFilterName(strings, filter);
    return ChipTheme(
      data: theme,
      child: WrappingChip.filter(
        key: ValueKey('album-filter-${filter.name}'),
        label: strings.albumFilterChip(name, count),
        semanticsLabel: strings.albumFilterSpoken(name, count),
        selected: selected == filter,
        avatar: filter == AlbumFilter.missing
            ? Icon(ItemState.missing.stateIcon, color: tone.accent)
            : null,
        onSelected: (_) => onChoose(filter),
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    if (scale >= 1.3) {
      return Wrap(spacing: 8, runSpacing: 8, children: children);
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0) const SizedBox(width: 8),
            child,
          ],
        ],
      ),
    );
  }
}

class AlbumFilterEmpty extends StatelessWidget {
  const AlbumFilterEmpty({
    required this.filter,
    required this.isStale,
    required this.onShowAll,
    super.key,
  });

  final AlbumFilter filter;

  final bool isStale;

  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              isStale
                  ? strings.albumFilterNoneStale(
                      albumFilterName(strings, filter),
                    )
                  : albumFilterEmpty(strings, filter),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: onShowAll,
            child: Text(strings.albumFilterShowAll),
          ),
        ],
      ),
    );
  }
}
