import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../artwork/row_thumbnail.dart';
import 'wanted_controller.dart';

String wantedItemName(
  BuildContext context,
  AppLocalizations strings,
  LibraryItem item,
) => switch (item) {
  Episode() => '${_title(strings, item)} ${_number(context, strings, item)}',
  Album(:final parentTitle?) ||
  Book(:final parentTitle?) => '$parentTitle - ${_title(strings, item)}',
  _ => _title(strings, item),
};

String _title(AppLocalizations strings, LibraryItem item) {
  final title = switch (item) {
    Episode(:final parentTitle?) => parentTitle,
    _ => item.title,
  };
  return title.isEmpty ? strings.wantedNoTitle : title;
}

String _number(
  BuildContext context,
  AppLocalizations strings,
  Episode episode,
) => episodeNumbering(
  context,
  episode,
  strings.wantedEpisodeNumber(
    '${episode.seasonNumber}'.padLeft(2, '0'),
    '${episode.episodeNumber}'.padLeft(2, '0'),
  ),
);

class WantedTile extends StatelessWidget {
  const WantedTile({
    required this.item,
    required this.kind,
    required this.sort,
    required this.selected,
    required this.canSearch,
    required this.canMonitor,
    required this.tracksLastSearch,
    required this.onToggle,
    required this.onOpen,
    required this.onSearch,
    required this.onMonitor,
    super.key,
  });

  final LibraryItem item;
  final WantedKind kind;
  final WantedSort sort;

  final bool? selected;

  final bool canSearch;

  final bool canMonitor;

  final bool tracksLastSearch;

  final VoidCallback onToggle;
  final VoidCallback onOpen;

  final VoidCallback? onSearch;

  final VoidCallback? onMonitor;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final title = Text(_title(strings, item));
    final subject = item;
    final thumbnail = switch (subject) {
      Episode() => EpisodeThumbnail(
        instanceId: subject.ref.instanceId,
        images: subject.images,
        title: subject.parentTitle ?? subject.title,
      ),
      _ when subject.images.isNotEmpty => PosterThumbnail(
        instanceId: subject.ref.instanceId,
        kind: subject.ref.kind,
        images: subject.images,
      ),
      _ => null,
    };
    final subtitle = _Details(
      item: item,
      kind: kind,
      sort: sort,
      tracksLastSearch: tracksLastSearch,
      badged: thumbnail != null,
    );
    final leading = thumbnail == null
        ? null
        : StateLeading(
            thumbnail: thumbnail,
            width: subject is Episode ? 72 : 40,
            badge: StateBadge.item(
              context,
              item.state,
              announce: !item.state.needsWord,
            ),
          );
    if (selected case final selected?) {
      return StateAccent(
        state: item.state,
        child: CheckboxListTile(
          tileColor: StateAccent.tint(context, item.state),
          controlAffinity: ListTileControlAffinity.leading,
          value: selected,
          onChanged: canSearch ? (_) => onToggle() : null,
          title: title,
          subtitle: subtitle,
          secondary: leading,
        ),
      );
    }
    final ui = UiLocalizations.of(context);
    final name = wantedItemName(context, strings, item);
    final monitored = item.monitored;
    final search = RowAction(
      icon: Icons.search,
      label: ui.rowActionSearch,
      spoken: strings.wantedSearchItem(name),
      onInvoke: canSearch ? onSearch : null,
    );
    final monitor = RowAction(
      icon: monitored ? Icons.bookmark_border : Icons.bookmark,
      label: monitored ? ui.rowActionUnmonitor : ui.rowActionMonitor,
      spoken: monitored
          ? strings.wantedUnmonitorItem(name)
          : strings.wantedMonitorItem(name),
      onInvoke: canMonitor ? onMonitor : null,
    );
    return Semantics(
      customSemanticsActions: rowSemanticsActions([search, monitor]),
      child: StateAccent(
        state: item.state,
        child: ListTile(
          tileColor: StateAccent.tint(context, item.state),
          leading: leading,
          title: title,
          subtitle: subtitle,
          onTap: onOpen,
          onLongPress: canSearch ? onToggle : null,
          trailing: canSearch
              ? IconButton(
                  icon: const Icon(Icons.search),
                  tooltip: search.spoken,
                  onPressed: onSearch,
                )
              : null,
        ),
      ),
    );
  }
}

DateTime? _known(DateTime? date) =>
    date == null || date.year < 1900 ? null : date;

(String, String)? _release(
  BuildContext context,
  AppLocalizations strings,
  Movie movie,
  WantedSort sort,
  DateTime now, {
  bool bare = false,
}) {
  final dates = [
    (
      WantedSort.digitalRelease,
      strings.calendarDigitalRelease,
      movie.digitalRelease,
    ),
    (
      WantedSort.physicalRelease,
      strings.calendarPhysicalRelease,
      movie.physicalRelease,
    ),
    (WantedSort.inCinemas, strings.calendarInCinemas, movie.inCinemas),
  ];
  final known = [
    for (final (order, word, date) in dates)
      if (_known(date) case final date?) (order, word, date),
  ];
  if (known.isEmpty) return null;
  final (_, word, release) = known.firstWhere(
    (entry) => entry.$1 == sort,
    orElse: () => known.first,
  );
  final date = DateTime(release.year, release.month, release.day);
  final upcoming = date.isAfter(DateTime(now.year, now.month, now.day));
  final compact = formatCompactWhen(context, date, now: now, withTime: false);
  final spoken = formatDay(context, date);
  return upcoming
      ? (
          bare ? compact : strings.wantedReleaseUpcoming(word, compact),
          strings.wantedReleaseUpcoming(word, spoken),
        )
      : (
          bare ? compact : strings.wantedRelease(word, compact),
          strings.wantedRelease(word, spoken),
        );
}

(String, String)? _worksRelease(
  BuildContext context,
  AppLocalizations strings,
  DateTime? releaseDate,
  DateTime now, {
  bool bare = false,
}) {
  final released = _known(releaseDate);
  if (released == null) return null;
  final date = DateTime(released.year, released.month, released.day);
  final upcoming = date.isAfter(DateTime(now.year, now.month, now.day));
  final word = strings.calendarReleased;
  final compact = formatCompactWhen(context, date, now: now, withTime: false);
  final spoken = formatDay(context, date);
  return upcoming
      ? (
          bare ? compact : strings.wantedReleaseUpcoming(word, compact),
          strings.wantedReleaseUpcoming(word, spoken),
        )
      : (
          bare ? compact : strings.wantedRelease(word, compact),
          strings.wantedRelease(word, spoken),
        );
}

(String, String) _same(String text) => (text, text);

(String, String)? wantedWhen(
  BuildContext context,
  AppLocalizations strings,
  LibraryItem item,
  WantedSort sort,
  DateTime now,
) => switch (item) {
  Episode(:final airDateUtc?, :final seriesType, :final airDay)
      when seriesType != SeriesType.daily || airDay == null =>
    (
      formatCompactWhen(context, airDateUtc, now: now, withTime: false),
      strings.wantedAired(formatDay(context, airDateUtc)),
    ),
  Movie() => _release(context, strings, item, sort, now, bare: true),
  Album(:final releaseDate) || Book(:final releaseDate) => _worksRelease(
    context,
    strings,
    releaseDate,
    now,
    bare: true,
  ),
  _ => null,
};

String wantedCardTitle(AppLocalizations strings, LibraryItem item) =>
    _title(strings, item);

String? wantedCardNumber(
  BuildContext context,
  AppLocalizations strings,
  LibraryItem item,
) => switch (item) {
  Episode() => _number(context, strings, item),
  _ => item.parentTitle,
};

class _Details extends StatelessWidget {
  const _Details({
    required this.item,
    required this.kind,
    required this.sort,
    required this.tracksLastSearch,
    required this.badged,
  });

  final LibraryItem item;
  final WantedKind kind;
  final WantedSort sort;
  final bool tracksLastSearch;
  final bool badged;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final item = this.item;
    final quality = switch (item) {
      Movie(:final file, :final fileQuality) =>
        file?.quality?.name ?? fileQuality,
      Episode(:final file) => file?.quality?.name,
      _ => null,
    };
    final lines = <(String, String)>[
      if (item is Episode) ...[
        _same(
          [
            _number(context, strings, item),
            if (item.title.isNotEmpty) item.title,
          ].join(' · '),
        ),
        if (item.airDateUtc case final aired?
            when item.seriesType != SeriesType.daily || item.airDay == null)
          (
            formatCompactWhen(
              context,
              aired,
              now: DateTime.now(),
              withTime: false,
            ),
            strings.wantedAired(formatDay(context, aired)),
          ),
      ] else ...[
        if (item.parentTitle case final parent?) _same(parent),
        if (item.year case final year?
            when item is! Album && !(item is Book && item.releaseDate != null))
          _same('$year'),
        if (item is Movie)
          ?_release(context, strings, item, sort, DateTime.now()),
        if (item case Album(:final releaseDate) || Book(:final releaseDate))
          ?_worksRelease(context, strings, releaseDate, DateTime.now()),
      ],
      if (kind == WantedKind.cutoffUnmet)
        if (switch ((quality, item)) {
              (final quality?, Episode(:final qualityCutoff?)) ||
              (
                final quality?,
                Movie(:final qualityCutoff?),
              ) => strings.wantedQualityCutoff(quality, qualityCutoff),
              (null, Episode(:final qualityCutoff?)) ||
              (
                null,
                Movie(:final qualityCutoff?),
              ) => strings.wantedCutoffOnly(qualityCutoff),
              (final quality, _) => quality,
            }
            case final cutoff?)
          _same(cutoff),
      if (switch (item) {
        Episode() => true,
        Movie(:final lastSearchTime) ||
        Album(:final lastSearchTime) ||
        Book(
          :final lastSearchTime,
        ) => lastSearchTime != null || tracksLastSearch,
        _ => false,
      })
        _same(
          lastSearchedLabel(
            context,
            UiLocalizations.of(context),
            switch (item) {
              Episode(:final lastSearchTime) ||
              Movie(:final lastSearchTime) ||
              Album(:final lastSearchTime) ||
              Book(:final lastSearchTime) => lastSearchTime,
              _ => null,
            },
            DateTime.now(),
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (shown, spoken) in lines)
          Text(shown, semanticsLabel: spoken),
        if (!badged || item.state.needsWord)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: ItemStateLine(item.state),
          ),
      ],
    );
  }
}
