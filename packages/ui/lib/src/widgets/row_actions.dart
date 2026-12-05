import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

class RowAction {
  const RowAction({
    required this.icon,
    required this.label,
    required this.spoken,
    required this.onInvoke,
  });

  final IconData icon;

  final String label;

  final String spoken;

  final VoidCallback? onInvoke;

  bool get enabled => onInvoke != null;
}

Map<CustomSemanticsAction, VoidCallback> rowSemanticsActions(
  Iterable<RowAction?> actions,
) => {
  for (final action in actions)
    if (action != null && action.onInvoke != null)
      CustomSemanticsAction(label: action.spoken): action.onInvoke!,
};

class SwipeActions extends StatelessWidget {
  const SwipeActions({
    required this.dismissKey,
    required this.child,
    this.start,
    this.end,
    super.key,
  });

  final Key dismissKey;

  final RowAction? start;

  final RowAction? end;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final start = this.start?.enabled ?? false ? this.start : null;
    final end = this.end?.enabled ?? false ? this.end : null;
    if (start == null && end == null) return child;
    return Dismissible(
      key: dismissKey,
      direction: switch ((start, end)) {
        (_?, _?) => DismissDirection.horizontal,
        (_?, null) => DismissDirection.startToEnd,
        _ => DismissDirection.endToStart,
      },
      dismissThresholds: const {
        DismissDirection.startToEnd: 0.25,
        DismissDirection.endToStart: 0.25,
      },
      confirmDismiss: (direction) async {
        final action = direction == DismissDirection.startToEnd ? start : end;
        action?.onInvoke?.call();
        return false;
      },
      background: _Backdrop(action: start ?? end!, atStart: start != null),
      secondaryBackground: start != null && end != null
          ? _Backdrop(action: end, atStart: false)
          : null,
      child: child,
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.action, required this.atStart});

  final RowAction action;

  final bool atStart;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: ColoredBox(
        color: colors.secondaryContainer,
        child: Align(
          alignment: atStart
              ? AlignmentDirectional.centerStart
              : AlignmentDirectional.centerEnd,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(action.icon, color: colors.onSecondaryContainer),
                Text(
                  action.label,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: colors.onSecondaryContainer),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
