import 'package:material_ui/material_ui.dart';

import 'screen_margin.dart';

class StateMessage extends StatelessWidget {
  const StateMessage({
    required this.icon,
    required this.message,
    this.action,
    this.announce = false,
    super.key,
  });

  final IconData icon;

  final String message;

  final Widget? action;

  final bool announce;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      icon,
                      size: 48,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    liveRegion: announce,
                    child: Text(
                      message,
                      style: theme.textTheme.bodyLarge,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (action case final action?) ...[
                    const SizedBox(height: 24),
                    action,
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
