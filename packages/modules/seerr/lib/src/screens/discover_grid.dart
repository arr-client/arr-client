library;

import 'dart:async';
import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/seerr_localizations.dart';
import 'labels.dart';
import 'request_look.dart';
import 'title_parts.dart';

const discoverGridGap = 8.0;

const _narrowTile = 136.0;
const _wideTile = 272.0;
const _largestPoster = 260.0;
const _captionGap = 6.0;
const _largeText = 1.3;

double _textScale(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) / 14;

class DiscoverGridShape {
  const DiscoverGridShape._({
    required this.columns,
    required this.tile,
    required this.poster,
    required this.extent,
    required this.below,
  });

  factory DiscoverGridShape.of(
    BuildContext context, {
    required double available,
    required List<(DiscoveryTitle, bool)> titles,
  }) {
    final minimum = _textScale(context) > _largeText ? _wideTile : _narrowTile;
    final columns = math.max(
      1,
      (available + discoverGridGap) ~/ (minimum + discoverGridGap),
    );
    final tile = (available - (columns - 1) * discoverGridGap) / columns;
    final poster = math.min(tile, _largestPoster);
    final below = _badgeStack(context, poster - 8) + 8 > poster * 1.5;
    return DiscoverGridShape._(
      columns: columns,
      tile: tile,
      poster: poster,
      below: below,
      extent:
          poster * 1.5 +
          _captionGap +
          _captionHeight(context, titles, poster, below: below) +
          discoverGridGap,
    );
  }

  final int columns;

  final double tile;

  final double poster;

  final double extent;

  final bool below;
}

class _Badge {
  const _Badge(this.tone, this.icon, this.text);

  final StateTone tone;

  final IconData icon;

  final String text;
}

List<_Badge> _badges(
  BuildContext context,
  DiscoveryTitle title, {
  required bool unread,
}) {
  final strings = SeerrLocalizations.of(context);
  final neutral = ItemState.unmonitored.tone(context);
  final look = requestLook(
    strings,
    title.requestStatus,
    title.availability,
    forTitle: true,
  );
  final look4k = requestLook(
    strings,
    title.requestStatus4k,
    title.availability4k,
    forTitle: true,
  );
  return [
    if (look != null)
      _Badge(look.tone(context), look.icon, look.word)
    else
      _Badge(
        neutral,
        availabilityIcon(title.availability),
        availabilityLabel(strings, title.availability),
      ),
    if (look4k != null)
      _Badge(look4k.tone(context), look4k.icon, strings.in4k(look4k.word)),
    if (unread) _Badge(neutral, Icons.sync_problem, strings.statusUnreadShort),
  ];
}

List<String> _stateWords(SeerrLocalizations strings) => [
  strings.stateWaiting,
  strings.stateApproved,
  strings.stateFetching,
  strings.stateAvailable,
  strings.stateCompleted,
  strings.statePartly,
  strings.stateDeclined,
  strings.stateFailed,
  strings.stateRemoved,
  strings.stateBlocklisted,
  strings.stateUnknown,
  availabilityLabel(strings, Availability.unknown),
];

double _chipHeight(BuildContext context, String word, double within) {
  final scaler = MediaQuery.textScalerOf(context);
  final icon = scaler.scale(16);
  final painter = TextPainter(
    text: TextSpan(text: word, style: Theme.of(context).textTheme.bodyMedium),
    textDirection: Directionality.of(context),
    textScaler: scaler,
  )..layout(maxWidth: math.max(1, within - 12 - icon - 4));
  final height = math.max(painter.height, icon) + 12;
  painter.dispose();
  return height;
}

double _badgeStack(BuildContext context, double within) {
  final strings = SeerrLocalizations.of(context);
  final words = _stateWords(strings);
  double tallest(Iterable<String> some) =>
      some.map((word) => _chipHeight(context, word, within)).reduce(math.max);
  return tallest(words) +
      tallest([for (final word in words) strings.in4k(word)]) +
      _chipHeight(context, strings.statusUnreadShort, within);
}

double _captionHeight(
  BuildContext context,
  List<(DiscoveryTitle, bool)> titles,
  double width, {
  required bool below,
}) {
  final strings = SeerrLocalizations.of(context);
  final text = Theme.of(context).textTheme;
  final scaler = MediaQuery.textScalerOf(context);
  final direction = Directionality.of(context);
  double measure(InlineSpan value, TextStyle? style, [double? within]) {
    final painter = TextPainter(
      text: TextSpan(style: style, children: [value]),
      textDirection: direction,
      textScaler: scaler,
    )..layout(maxWidth: within ?? width);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  final words = _stateWords(strings);
  double chip(String word) => _chipHeight(context, word, width);
  final reserved = below
      ? words.map(chip).reduce(math.max) +
            words.map((word) => chip(strings.in4k(word))).reduce(math.max)
      : 0.0;
  var tallest = 0.0;
  for (final (title, unread) in titles) {
    var height =
        measure(TextSpan(text: title.title), text.titleSmall) +
        measure(titleFactsSpan(context, strings, title), text.bodySmall);
    if (below) {
      height += reserved + (unread ? chip(strings.statusUnreadShort) : 0);
    }
    if (height > tallest) tallest = height;
  }
  return tallest + 2;
}

class DiscoverTile extends StatefulWidget {
  const DiscoverTile({
    required this.title,
    required this.artwork,
    required this.posterWidth,
    required this.onTap,
    required this.onShown,
    required this.below,
    this.reading = false,
    this.sending = false,
    this.unread = false,
    super.key,
  });

  final DiscoveryTitle title;

  final ArtworkLoader artwork;

  final double posterWidth;

  final VoidCallback onTap;

  final VoidCallback onShown;

  final bool below;

  final bool reading;

  final bool sending;

  final bool unread;

  @override
  State<DiscoverTile> createState() => _DiscoverTileState();
}

class _DiscoverTileState extends State<DiscoverTile> {
  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(DiscoverTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    _start();
  }

  void _start() => scheduleMicrotask(() {
    if (mounted) widget.onShown();
  });

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final title = widget.title;
    final badges = _badges(context, title, unread: widget.unread);
    final below = widget.below;
    final look4k = requestLook(
      strings,
      title.requestStatus4k,
      title.availability4k,
      forTitle: true,
    );
    final state = badges.first.text;
    final state4k = look4k == null ? null : strings.in4k(look4k.word);
    final busy = widget.sending || widget.reading;
    final label = [
      title.title,
      mediaTypeLabel(strings, title.mediaType),
      if (title.year case final year?) '$year',
      if (title.rating case final rating?) strings.titleRating(rating),
      state,
      ?state4k,
      if (widget.unread) strings.statusUnreadShort,
      if (widget.sending)
        strings.sending
      else if (widget.reading)
        strings.requestStatusReading,
    ].join(', ');
    final chips = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        for (final badge in badges)
          StateChip(tone: badge.tone, icon: badge.icon, text: badge.text),
      ],
    );
    return Semantics(
      button: true,
      label: label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: widget.onTap,
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: widget.posterWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: widget.posterWidth * 1.5,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        TitlePoster(
                          title: title,
                          artwork: widget.artwork,
                          width: widget.posterWidth,
                          initials: true,
                        ),
                        if (busy)
                          Align(
                            alignment: Alignment.topCenter,
                            child: LinearProgressIndicator(
                              semanticsLabel: widget.sending
                                  ? strings.sending
                                  : strings.requestStatusReading,
                            ),
                          ),
                        if (!below)
                          Padding(
                            padding: const EdgeInsets.all(4),
                            child: Align(
                              alignment: AlignmentDirectional.bottomStart,
                              child: chips,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (below)
                  Padding(padding: const EdgeInsets.only(top: 4), child: chips),
                const SizedBox(height: _captionGap),
                Text(title.title, style: theme.textTheme.titleSmall),
                Text.rich(
                  titleFactsSpan(context, strings, title),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
