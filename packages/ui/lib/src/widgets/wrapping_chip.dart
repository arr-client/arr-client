import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

const _chipPadding = 8.0;

class WrappingChip extends StatelessWidget {
  const WrappingChip.choice({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.avatar,
    this.tooltip,
    this.semanticsLabel,
    super.key,
  }) : _choice = true;

  const WrappingChip.filter({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.avatar,
    this.tooltip,
    this.semanticsLabel,
    super.key,
  }) : _choice = false;

  final String label;

  final bool selected;

  final ValueChanged<bool>? onSelected;

  final Widget? avatar;

  final String? tooltip;

  final String? semanticsLabel;

  final bool _choice;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scaler = MediaQuery.textScalerOf(context);
      final labelSpace = lerpDouble(
        8,
        4,
        (scaler.scale(14) / 14 - 1).clamp(0, 1).toDouble(),
      )!;
      final painter = TextPainter(
        text: TextSpan(
          text: ' ',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      final line = painter.height;
      painter.dispose();
      final iconWidth = avatar != null || selected ? line : 0.0;
      final iconBox = BoxConstraints.tightFor(width: iconWidth, height: line);
      final shownAvatar =
          avatar ??
          ExcludeSemantics(
            child: selected ? const Icon(Icons.check) : const SizedBox.shrink(),
          );
      final room =
          constraints.maxWidth - 2 * (_chipPadding + labelSpace) - iconWidth;
      final text = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: math.max(0, room)),
        child: Builder(
          builder: (context) => DefaultTextStyle(
            style: DefaultTextStyle.of(context).style,
            child: Text(label, semanticsLabel: semanticsLabel),
          ),
        ),
      );
      return _choice
          ? ChoiceChip(
              label: text,
              avatar: shownAvatar,
              avatarBoxConstraints: iconBox,
              padding: const EdgeInsets.all(_chipPadding),
              labelPadding: EdgeInsets.symmetric(horizontal: labelSpace),
              showCheckmark: avatar != null,
              tooltip: tooltip,
              selected: selected,
              onSelected: onSelected,
            )
          : FilterChip(
              label: text,
              avatar: shownAvatar,
              avatarBoxConstraints: iconBox,
              padding: const EdgeInsets.all(_chipPadding),
              labelPadding: EdgeInsets.symmetric(horizontal: labelSpace),
              showCheckmark: avatar != null,
              tooltip: tooltip,
              selected: selected,
              onSelected: onSelected,
            );
    },
  );
}
