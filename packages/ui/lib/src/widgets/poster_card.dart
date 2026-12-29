import 'package:core/core.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import '../theme/cinema_colors.dart';
import '../theme/cinema_text.dart';
import 'artwork_poster.dart';

@immutable
class PosterChip {
  const PosterChip({required this.icon, required this.label, this.color});

  final IconData icon;

  final Color? color;

  final String label;
}

class PosterCard extends StatefulWidget {
  const PosterCard({
    required this.kind,
    required this.images,
    required this.artwork,
    required this.title,
    required this.width,
    this.detail,
    this.reason,
    this.spokenReason,
    this.chip,
    this.corner,
    this.rating,
    this.onTap,
    this.onLongPress,
    this.longPressLabel,
    this.extraActions = const {},
    this.hint,
    this.index,
    this.count,
    this.square = false,
    this.extraReasonLines = 0,
    this.heroTag,
    super.key,
  });

  final MediaKind kind;

  final List<MediaImage> images;

  final ArtworkLoader? artwork;

  final String title;

  final double width;

  final String? detail;

  final String? reason;

  final String? spokenReason;

  final PosterChip? chip;

  final Widget? corner;

  final double? rating;

  final VoidCallback? onTap;

  final VoidCallback? onLongPress;

  final String? longPressLabel;

  final Map<String, VoidCallback> extraActions;

  final String? hint;

  final int? index;

  final int? count;

  final bool square;

  final int extraReasonLines;

  final Object? heroTag;

  static const gap = 8.0;

  static const focusRingKey = ValueKey('posterFocusRing');

  static const focusRingWidth = 3.0;

  static const aspect = 1.5;

  static const squareAspect = 1.0;

  static const _cornerRadius = 8.0;

  static const _chipFloor = 104.0;

  static const _largeText = 2.0;

  static double widthFor(double screenWidth) {
    if (screenWidth >= 1200) return 176;
    if (screenWidth >= 840) return 152;
    if (screenWidth >= 600) return 128;
    return 104;
  }

  static double heightFor(
    BuildContext context, {
    required double width,
    bool reason = false,
    bool square = false,
    int extraReasonLines = 0,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = Theme.of(context).textTheme;
    final titleStyle = style.titleSmall;
    final reasonStyle = style.bodyMedium;
    double line(TextStyle? text) {
      final size = text?.fontSize ?? 14;
      return scaler.scale(size) * (text?.height ?? 1.43) + 1;
    }

    final large = scaler.scale(14) / 14 >= _largeText;
    final titleLines = large ? 3 : 2;
    final reasonLines = reason ? (large ? 2 : 1) + extraReasonLines : 0;
    return width * (square ? squareAspect : aspect) +
        gap +
        titleLines * line(titleStyle) +
        reasonLines * line(reasonStyle) +
        gap;
  }

  String _label(BuildContext context) {
    final l10n = UiLocalizations.of(context);
    final parts = <String>[
      title,
      if (chip case PosterChip(:final label) when label != reason) label,
      if (spokenReason ?? reason case final reason? when reason.isNotEmpty)
        reason,
      if (rating case final rating?) l10n.posterCardRatingSpoken(rating),
      if (index case final at? when count != null)
        l10n.posterCardPosition(at + 1, count!),
    ];
    return parts.join(l10n.posterCardSeparator);
  }

  @override
  State<PosterCard> createState() => _PosterCardState();
}

class _PosterCardState extends State<PosterCard> {
  static _PosterCardState? _flying;

  bool _armed = false;

  bool _focused = false;

  Animation<double>? _covered;

  PosterCard get _card => widget;

  bool get _hasPicture {
    final loader = _card.artwork;
    return loader != null &&
        _card.images.any((image) => loader.image(image) != null);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = ModalRoute.of(context)?.secondaryAnimation;
    if (next == _covered) return;
    _covered?.removeStatusListener(_onCovered);
    _covered = next?..addStatusListener(_onCovered);
  }

  @override
  void dispose() {
    _covered?.removeStatusListener(_onCovered);
    if (_flying == this) _flying = null;
    super.dispose();
  }

  void _onCovered(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) _release();
  }

  void _release() {
    if (_armed) setState(() => _armed = false);
  }

  void _arm() {
    if (_card.heroTag == null ||
        !_hasPicture ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    _flying?._release();
    _flying = this;
    setState(() => _armed = true);
  }

  VoidCallback? _tap() {
    final onTap = _card.onTap;
    if (onTap == null) return null;
    return () {
      _arm();
      onTap();
    };
  }

  Widget _posterOf(BuildContext context, Widget poster) {
    if (!_armed) return poster;
    return Hero(tag: _card.heroTag!, child: poster);
  }

  @override
  Widget build(BuildContext context) {
    final card = _card;
    final width = card.width;
    final radius = BorderRadius.circular(PosterCard._cornerRadius);
    final note = card.reason;
    final badge = card.chip;
    final onTap = _tap();
    final onLongPress = card.onLongPress;
    return SizedBox(
      width: width,
      child: Semantics(
        container: true,
        button: onTap != null,
        label: card._label(context),
        hint: card.hint,
        onTap: onTap,
        onLongPress: onLongPress,
        customSemanticsActions: {
          if (onLongPress != null && card.longPressLabel != null)
            CustomSemanticsAction(label: card.longPressLabel!): onLongPress,
          for (final MapEntry(:key, :value) in card.extraActions.entries)
            CustomSemanticsAction(label: key): value,
        },
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          onFocusChange: (focused) {
            if (focused != _focused) setState(() => _focused = focused);
          },
          borderRadius: radius,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _posterOf(
                context,
                SizedBox(
                  width: width,
                  height:
                      width *
                      (card.square
                          ? PosterCard.squareAspect
                          : PosterCard.aspect),
                  child: ClipRRect(
                    borderRadius: radius,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ArtworkPoster(
                          kind: card.kind,
                          images: card.images,
                          artwork: card.artwork,
                          width: width,
                          title: card.title,
                          detail: card.detail,
                          typographic: true,
                          fade: true,
                        ),
                        if (_focused)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: DecoratedBox(
                                key: PosterCard.focusRingKey,
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: CinemaColors.of(context).accent,
                                    width: PosterCard.focusRingWidth,
                                  ),
                                  borderRadius: radius,
                                ),
                              ),
                            ),
                          ),
                        if (card.rating case final rating?)
                          PositionedDirectional(
                            bottom: 4,
                            start: 4,
                            child: _Rating(rating: rating, limit: width - 8),
                          ),
                        if (card.corner case final corner? when badge == null)
                          PositionedDirectional(top: 4, end: 4, child: corner),
                        if (badge != null)
                          PositionedDirectional(
                            top: 4,
                            end: 4,
                            child: _Chip(
                              chip: badge,
                              withWord: width >= PosterCard._chipFloor,
                              limit: width - 8,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: PosterCard.gap),
              Text(
                card.title,
                maxLines:
                    MediaQuery.textScalerOf(context).scale(14) / 14 >=
                        PosterCard._largeText
                    ? 3
                    : 2,
                overflow: TextOverflow.ellipsis,
                style: CinemaText.cardTitle(context),
              ),
              if (note != null && note.isNotEmpty)
                Text(
                  note,
                  maxLines:
                      (MediaQuery.textScalerOf(context).scale(14) / 14 >=
                              PosterCard._largeText
                          ? 2
                          : 1) +
                      card.extraReasonLines,
                  overflow: TextOverflow.ellipsis,
                  style: CinemaText.reason(context),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Rating extends StatelessWidget {
  const _Rating({required this.rating, required this.limit});

  final double rating;

  final double limit;

  @override
  Widget build(BuildContext context) {
    const cinema = CinemaColors.dark;
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: cinema.text);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: limit),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: cinema.scrim,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.star, size: 14, color: cinema.text),
                const SizedBox(width: 4),
                Text(
                  UiLocalizations.of(context).posterCardRating(rating),
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: style,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.chip,
    required this.withWord,
    required this.limit,
  });

  final PosterChip chip;

  final bool withWord;

  final double limit;

  @override
  Widget build(BuildContext context) {
    const cinema = CinemaColors.dark;
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: cinema.text);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: limit),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: cinema.scrim,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(chip.icon, size: 14, color: chip.color ?? cinema.text),
                if (withWord) ...[
                  const SizedBox(width: 4),
                  Text(
                    chip.label,
                    maxLines: 1,
                    textScaler: TextScaler.noScaling,
                    style: style,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
