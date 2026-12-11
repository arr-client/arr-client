library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

class ToneCard extends StatelessWidget {
  const ToneCard({
    required this.tone,
    required this.spoken,
    required this.child,
    super.key,
  });

  final StateTone tone;

  final String spoken;

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: tone.container,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: StateAccent.toned(
        tone: tone,
        child: Semantics(
          container: true,
          label: spoken,
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: StateAccent.barWidth + 12,
                end: 12,
                top: 12,
                bottom: 12,
              ),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

class ToneFact extends StatelessWidget {
  const ToneFact({
    required this.icon,
    required this.text,
    required this.tone,
    super.key,
  });

  final IconData icon;

  final String text;

  final StateTone tone;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        icon,
        size: MediaQuery.textScalerOf(context).scale(16),
        color: tone.accent,
      ),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: tone.onContainer),
        ),
      ),
    ],
  );
}

class LabelledValue extends StatelessWidget {
  const LabelledValue({
    required this.icon,
    required this.label,
    required this.value,
    required this.tone,
    super.key,
  });

  final IconData icon;

  final String label;

  final String value;

  final StateTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: MediaQuery.textScalerOf(context).scale(20),
            color: tone.accent,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: tone.onContainer,
                  ),
                ),
                Text(
                  value,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: tone.onContainer,
                    fontWeight: FontWeight.bold,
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
