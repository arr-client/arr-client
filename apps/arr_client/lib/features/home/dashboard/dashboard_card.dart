library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

class DashboardRail extends StatelessWidget {
  const DashboardRail({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final margin =
        ListTileTheme.of(context).contentPadding ??
        const EdgeInsets.symmetric(horizontal: 16);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: margin.add(const EdgeInsets.symmetric(vertical: 4)),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, child) in children.indexed) ...[
              if (index > 0) const SizedBox(width: 12),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

class DashboardCard extends StatelessWidget {
  const DashboardCard({
    required this.tone,
    required this.width,
    required this.label,
    required this.child,
    this.onTap,
    super.key,
  });

  final StateTone tone;
  final double width;
  final String label;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      child: Semantics(
        container: true,
        button: onTap != null,
        label: label,
        onTap: onTap,
        excludeSemantics: true,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              Material(
                color: scheme.surfaceContainerHigh,
                child: InkWell(
                  onTap: onTap,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: child,
                  ),
                ),
              ),
              PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                width: StateAccent.barWidth,
                child: ExcludeSemantics(
                  child: IgnorePointer(child: ColoredBox(color: tone.accent)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DashboardRibbon extends StatelessWidget {
  const DashboardRibbon({
    required this.tone,
    required this.icon,
    required this.text,
    super.key,
  });

  final StateTone tone;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: tone.container),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 8, 4),
        child: DefaultTextStyle.merge(
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: tone.onContainer),
          child: Row(
            children: [
              Icon(
                icon,
                size: MediaQuery.textScalerOf(context).scale(16),
                color: tone.accent,
              ),
              const SizedBox(width: 6),
              Expanded(child: Text(text)),
            ],
          ),
        ),
      ),
    );
  }
}
