import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../artwork/row_thumbnail.dart';
import 'wanted_controller.dart';

/// What names [item] among all others: an episode also by its series and
/// number, an album or book also by its artist or author.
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

/// The season and episode, with what the series names the episode by: its
/// absolute number for anime, its air date for a daily series.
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

/// One wanted item. While selecting it is a checkbox; otherwise it opens the
/// item and has a button that searches for it.
class WantedTile extends StatelessWidget {
  const WantedTile({
    required this.item,
    required this.kind,
    required this.selected,
    required this.canSearch,
    required this.onToggle,
    required this.onOpen,
    required this.onSearch,
    super.key,
  });

  final LibraryItem item;
  final WantedKind kind;

  /// Null while not selecting.
  final bool? selected;

  /// Whether the item can be searched for at all.
  final bool canSearch;

  /// Selects or deselects.
  final VoidCallback onToggle;
  final VoidCallback onOpen;

  /// Null while a search cannot be sent now.
  final VoidCallback? onSearch;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final title = Text(_title(strings, item));
    final subtitle = _Details(item: item, kind: kind);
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
          secondary: thumbnail,
        ),
      );
    }
    return StateAccent(
      state: item.state,
      child: ListTile(
        tileColor: StateAccent.tint(context, item.state),
        leading: thumbnail,
        title: title,
        subtitle: subtitle,
        onTap: onOpen,
        onLongPress: canSearch ? onToggle : null,
        trailing: canSearch
            ? IconButton(
                icon: const Icon(Icons.search),
                tooltip: strings.wantedSearchItem(
                  wantedItemName(context, strings, item),
                ),
                onPressed: onSearch,
              )
            : null,
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.item, required this.kind});

  final LibraryItem item;
  final WantedKind kind;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final item = this.item;
    final quality = switch (item) {
      Movie(:final file) || Episode(:final file) => file?.quality?.name,
      _ => null,
    };
    final lines = [
      if (item is Episode) ...[
        [
          _number(context, strings, item),
          if (item.title.isNotEmpty) item.title,
        ].join(' · '),
        // A daily episode's day is in its number, as the network has it.
        if (item.airDateUtc case final aired?
            when item.seriesType != SeriesType.daily || item.airDay == null)
          strings.wantedAired(formatDay(context, aired)),
      ] else ...[
        ?item.parentTitle,
        if (item.year case final year?) '$year',
      ],
      if (kind == WantedKind.cutoffUnmet) ?quality,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final line in lines) Text(line),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: ItemStateLine(item.state),
        ),
      ],
    );
  }
}
