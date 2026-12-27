import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/cinema_colors.dart';
import '../theme/item_state_colors.dart';
import 'item_state_lines.dart';

enum CoverStateChipFit { wrap, scaleDown }

class CoverStateChip extends StatelessWidget {
  const CoverStateChip({
    required this.state,
    required this.word,
    required this.limit,
    this.withWord = true,
    this.circle = false,
    this.fit = CoverStateChipFit.wrap,
    this.tooltip = true,
    this.speaks = false,
    super.key,
  });

  final ItemState state;

  final String word;

  final double limit;

  final bool withWord;

  final bool circle;

  final CoverStateChipFit fit;

  final bool tooltip;

  final bool speaks;

  static const stackBelow = 112.0;

  static const circleSize = 28.0;

  static const iconSize = 14.0;

  static const circleIconSize = 16.0;

  @override
  Widget build(BuildContext context) {
    final body = circle ? _circle() : _pill(context);
    final tipped = tooltip ? Tooltip(message: word, child: body) : body;
    return speaks
        ? Semantics(label: word, excludeSemantics: true, child: tipped)
        : ExcludeSemantics(child: tipped);
  }

  Widget _circle() {
    const cinema = CinemaColors.dark;
    return DecoratedBox(
      decoration: BoxDecoration(color: cinema.scrim, shape: BoxShape.circle),
      child: SizedBox.square(
        dimension: circleSize,
        child: Icon(
          state.stateIcon,
          size: circleIconSize,
          color: ItemStateColors.dark.of(state).accent,
        ),
      ),
    );
  }

  Widget _pill(BuildContext context) {
    const cinema = CinemaColors.dark;
    final tone = ItemStateColors.dark.of(state);
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: cinema.text, letterSpacing: 0);
    final icon = Icon(state.stateIcon, size: iconSize, color: tone.accent);
    final scaled = fit == CoverStateChipFit.scaleDown;
    final stacked = withWord && limit + 8 < stackBelow;
    final Widget content;
    if (!withWord) {
      content = icon;
    } else if (scaled) {
      content = FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(width: 4),
            Text(
              word,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: style,
            ),
          ],
        ),
      );
    } else if (stacked) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          Text(
            word,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            textScaler: TextScaler.noScaling,
            style: style,
          ),
        ],
      );
    } else {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              word,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textScaler: TextScaler.noScaling,
              style: style,
            ),
          ),
        ],
      );
    }
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: math.max(limit, 0)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: cinema.scrim,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          child: content,
        ),
      ),
    );
  }
}
