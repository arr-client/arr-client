library;

import 'package:material_ui/material_ui.dart';

import 'screen_margin.dart';

class EmptyAction {
  const EmptyAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;

  final String label;

  final VoidCallback onPressed;
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.message,
    this.note,
    this.actions = const [],
    super.key,
  });

  final IconData icon;

  final String message;

  final String? note;

  final List<EmptyAction> actions;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: constraints.maxWidth,
              minHeight: constraints.maxHeight,
            ),
            child: Padding(
              padding: EdgeInsets.all(margin),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EmptyStateBody(
                    icon: icon,
                    message: message,
                    note: note,
                    actions: actions,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class EmptyStateBody extends StatelessWidget {
  const EmptyStateBody({
    required this.icon,
    required this.message,
    this.note,
    this.actions = const [],
    super.key,
  });

  final IconData icon;

  final String message;

  final String? note;

  final List<EmptyAction> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final buttons = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, action) in actions.indexed) ...[
          if (index > 0) const SizedBox(height: 8),
          _button(index, action),
        ],
      ],
    );
    final words = Column(
      children: [
        Text(
          message,
          style: theme.textTheme.bodyLarge,
          textAlign: TextAlign.center,
        ),
        if (note case final note?) ...[
          const SizedBox(height: 8),
          Text(
            note,
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
    final buttonsFirst = scale > 1 && actions.isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Icon(
            icon,
            size: 48,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        if (buttonsFirst) ...[buttons, const SizedBox(height: 16)],
        words,
        if (!buttonsFirst && actions.isNotEmpty) ...[
          const SizedBox(height: 24),
          buttons,
        ],
      ],
    );
  }

  Widget _button(int index, EmptyAction action) {
    final style = ButtonStyle(
      minimumSize: WidgetStateProperty.all(const Size(48, 48)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    final label = Text(action.label, textAlign: TextAlign.center);
    return index == 0
        ? FilledButton.icon(
            style: style,
            onPressed: action.onPressed,
            icon: Icon(action.icon),
            label: label,
          )
        : OutlinedButton.icon(
            style: style,
            onPressed: action.onPressed,
            icon: Icon(action.icon),
            label: label,
          );
  }
}
