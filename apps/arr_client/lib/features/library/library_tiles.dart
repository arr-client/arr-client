library;

import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'library_entry.dart';
import 'state_appearance.dart';

double _line(BuildContext context, TextStyle style) =>
    (MediaQuery.textScalerOf(context).scale(style.fontSize ?? 14) *
            (style.height ?? 1.5))
        .ceilToDouble();

double _iconSize(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14);

int _factLines(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) > 14 * 1.3 ? 3 : 2;

int _detailLines(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) > 14 * 1.3 ? 4 : 2;

int _stateLines(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) > 14 * 1.3 ? 2 : 1;

class _Tile extends StatelessWidget {
  const _Tile({
    required this.state,
    required this.label,
    required this.onTap,
    required this.onLongPress,
    required this.selected,
    required this.current,
    required this.child,
  });

  final ItemState state;

  final List<String?> label;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  final bool? selected;

  final bool current;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final barred = selected != null && onTap == null;
    return Semantics(
      button: true,
      enabled: barred ? false : null,
      checked: selected,
      selected: current ? true : null,
      label: label.nonNulls.join(', '),
      onTap: onTap,
      onLongPress: onLongPress,
      excludeSemantics: true,
      child: StateAccent(
        state: state,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: current
                  ? Theme.of(context).colorScheme.secondaryContainer
                  : StateAccent.tint(context, state),
            ),
            child: Opacity(opacity: barred ? 0.4 : 1, child: child),
          ),
        ),
      ),
    );
  }
}

class _Marked extends StatelessWidget {
  const _Marked({required this.selected, required this.poster, this.news});

  final bool? selected;
  final Widget poster;
  final SeriesNews? news;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final selected = this.selected;
    return Stack(
      fit: StackFit.expand,
      children: [
        poster,
        if (selected != null)
          Align(
            alignment: AlignmentDirectional.topStart,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  selected ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: selected ? colors.primary : colors.onSurface,
                ),
              ),
            ),
          ),
        if (news case SeriesNews(hasNew: true, :final newCount))
          Align(
            alignment: AlignmentDirectional.topEnd,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: NewMarker(count: newCount),
            ),
          ),
      ],
    );
  }
}

class _StateLine extends StatelessWidget {
  const _StateLine(this.state, {this.lines = 1, this.caughtUp = false});

  final ItemState state;
  final int lines;
  final bool caughtUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(
          state.icon,
          size: _iconSize(context),
          color: state.tone(context).accent,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            caughtUp
                ? UiLocalizations.of(context).caughtUp
                : state.label(AppLocalizations.of(context)),
            maxLines: lines,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class LibraryGridTile extends StatelessWidget {
  const LibraryGridTile({
    required this.entry,
    required this.artwork,
    required this.width,
    required this.fact,
    this.factLabel,
    required this.onTap,
    this.onLongPress,
    this.selected,
    this.instanceName,
    this.news,
    this.showsFact = false,
    this.current = false,
    super.key,
  });

  final LibraryEntry entry;
  final ArtworkLoader artwork;
  final double width;

  final SeriesNews? news;

  final bool showsFact;

  final String? fact;

  final String? factLabel;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  final bool? selected;
  final String? instanceName;

  final bool current;

  static double height(
    BuildContext context,
    double width, {
    required bool showsInstance,
    bool showsFact = false,
  }) {
    return width * 1.5 +
        4 +
        _captionHeight(
          context,
          showsInstance: showsInstance,
          showsFact: showsFact,
        );
  }

  static double _captionHeight(
    BuildContext context, {
    required bool showsInstance,
    required bool showsFact,
  }) {
    final text = Theme.of(context).textTheme;
    return 2 * _line(context, text.bodyMedium!) +
        math.max(
          _stateLines(context) * _line(context, text.bodySmall!),
          _iconSize(context),
        ) +
        (showsFact
            ? _factLines(context) * _line(context, text.bodySmall!)
            : 0) +
        (showsInstance ? _line(context, text.labelSmall!) : 0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = entry.item;
    return _Tile(
      state: item.state,
      label: [
        item.title,
        if (item.year case final year?) _year(context, year),
        _stateWord(context, item.state, news),
        if (news case SeriesNews(hasNew: true, :final newCount))
          NewMarker.spoken(UiLocalizations.of(context), newCount),
        factLabel ?? fact,
        instanceName,
      ],
      onTap: onTap,
      onLongPress: onLongPress,
      selected: selected,
      current: current,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Marked(
              selected: selected,
              news: news,
              poster: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ArtworkPoster(
                  kind: item.ref.kind,
                  images: item.images,
                  artwork: artwork,
                  width: width,
                  title: item.title,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: _captionHeight(
              context,
              showsInstance: instanceName != null,
              showsFact: showsFact,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
                _StateLine(
                  item.state,
                  lines: _stateLines(context),
                  caughtUp: news?.caughtUp ?? false,
                ),
                if (fact case final fact?)
                  Text(
                    fact,
                    maxLines: _factLines(context),
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (instanceName case final name?)
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class LibraryListTile extends StatelessWidget {
  const LibraryListTile({
    required this.entry,
    required this.artwork,
    required this.fact,
    this.factLabel,
    required this.onTap,
    this.onLongPress,
    this.selected,
    this.instanceName,
    this.news,
    this.current = false,
    super.key,
  });

  final LibraryEntry entry;
  final ArtworkLoader artwork;

  final String? fact;

  final String? factLabel;

  final SeriesNews? news;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  final bool? selected;
  final String? instanceName;

  final bool current;

  static const _posterWidth = 56.0;

  static double height(
    BuildContext context, {
    bool showsNews = false,
    bool showsFact = false,
  }) {
    final text = Theme.of(context).textTheme;
    final lines =
        2 * _line(context, text.bodyLarge!) +
        (showsFact ? _detailLines(context) : 1) *
            _line(context, text.bodySmall!) +
        math.max(_line(context, text.bodySmall!), _iconSize(context)) +
        (showsNews ? _markerHeight(context) : 0);
    return math.max(lines, _posterWidth * 1.5) + 16;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = entry.item;
    final details = [
      if (item.year case final year?) _year(context, year),
      ?fact,
      ?instanceName,
    ];
    return _Tile(
      state: item.state,
      label: [
        item.title,
        if (item.year case final year?) _year(context, year),
        ?factLabel ?? fact,
        ?instanceName,
        _stateWord(context, item.state, news),
        if (news case SeriesNews(hasNew: true, :final newCount))
          NewMarker.spoken(UiLocalizations.of(context), newCount),
      ],
      onTap: onTap,
      onLongPress: onLongPress,
      selected: selected,
      current: current,
      child: LayoutBuilder(
        builder: (context, constraints) => Padding(
          padding: EdgeInsets.symmetric(
            horizontal: screenMargin(constraints.maxWidth),
            vertical: 8,
          ),
          child: Row(
            children: [
              SizedBox(
                width: _posterWidth,
                height: _posterWidth * 1.5,
                child: _Marked(
                  selected: selected,
                  poster: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: ArtworkPoster(
                      kind: item.ref.kind,
                      images: item.images,
                      artwork: artwork,
                      width: _posterWidth,
                      title: item.title,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge,
                    ),
                    if (details.isNotEmpty)
                      Text(
                        details.join(' · '),
                        maxLines: fact != null ? _detailLines(context) : 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    _StateLine(item.state, caughtUp: news?.caughtUp ?? false),
                    if (news case final news?)
                      SizedBox(
                        height: _markerHeight(context),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: news.hasNew
                              ? NewMarker(count: news.newCount)
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

double _markerHeight(BuildContext context) =>
    math.max(
      _line(context, Theme.of(context).textTheme.bodyMedium!),
      _iconSize(context),
    ) +
    8;

String _stateWord(BuildContext context, ItemState state, SeriesNews? news) =>
    news != null && news.caughtUp
    ? UiLocalizations.of(context).caughtUp
    : state.label(AppLocalizations.of(context));

String _year(BuildContext context, int year) =>
    NumberFormat('0', Localizations.localeOf(context).toString()).format(year);
