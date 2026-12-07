import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import '../theme/item_state_colors.dart';
import 'item_state_lines.dart';

extension ItemStateWord on ItemState {
  bool get needsWord => switch (this) {
    ItemState.downloading || ItemState.downloaded || ItemState.missing => false,
    ItemState.needsAttention ||
    ItemState.partial ||
    ItemState.unmonitored ||
    ItemState.unreleased => true,
  };
}

class StateBadge extends StatelessWidget {
  const StateBadge({
    required this.tone,
    required this.icon,
    required this.word,
    this.announce = true,
    super.key,
  });

  StateBadge.item(
    BuildContext context,
    ItemState state, {
    bool announce = true,
    Key? key,
  }) : this(
         tone: state.tone(context),
         icon: state.stateIcon,
         word: state.stateLabel(UiLocalizations.of(context)),
         announce: announce,
         key: key,
       );

  final StateTone tone;
  final IconData icon;
  final String word;
  final bool announce;

  static const size = 24.0;

  @override
  Widget build(BuildContext context) {
    final badge = Tooltip(
      message: word,
      triggerMode: TooltipTriggerMode.longPress,
      excludeFromSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tone.container,
          shape: BoxShape.circle,
          border: Border.all(color: tone.accent, width: 1.5),
        ),
        child: SizedBox.square(
          dimension: size,
          child: Icon(icon, size: 16, color: tone.accent),
        ),
      ),
    );
    return announce
        ? Semantics(label: word, child: badge)
        : ExcludeSemantics(child: badge);
  }
}

class StateThumbnail extends StatelessWidget {
  const StateThumbnail({
    required this.thumbnail,
    required this.badge,
    super.key,
  });

  final Widget thumbnail;
  final Widget badge;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      thumbnail,
      PositionedDirectional(end: 4, bottom: 4, child: badge),
    ],
  );
}
