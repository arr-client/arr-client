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
    this.filled = false,
    super.key,
  });

  final StateTone tone;
  final double width;
  final bool filled;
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
                color: filled ? tone.container : scheme.surfaceContainerHigh,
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

class StateCard extends StatelessWidget {
  const StateCard({
    required this.tone,
    required this.width,
    required this.label,
    required this.title,
    required this.badge,
    this.thumbnail,
    this.subtitle,
    this.when,
    this.word,
    this.extra,
    this.onTap,
    super.key,
  });

  final StateTone tone;
  final double width;
  final String label;
  final String title;
  final Widget badge;
  final Widget? thumbnail;
  final String? subtitle;
  final String? when;
  final Widget? word;
  final Widget? extra;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleText = Text(
      title,
      style: theme.textTheme.titleSmall,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    );
    const inset = 12 + StateAccent.barWidth;
    return DashboardCard(
      tone: tone,
      width: width,
      filled: true,
      label: label,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (thumbnail case final thumbnail?)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: StateAccent.barWidth,
              ),
              child: StateThumbnail(thumbnail: thumbnail, badge: badge),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(inset, 8, 12, 0),
            child: thumbnail == null
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      badge,
                      const SizedBox(width: 8),
                      Expanded(child: titleText),
                    ],
                  )
                : titleText,
          ),
          if (subtitle case final subtitle?)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(inset, 4, 12, 0),
              child: Text(
                subtitle,
                style: theme.textTheme.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          if (when case final date?)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(inset, 4, 12, 0),
              child: Text(date, style: theme.textTheme.bodySmall),
            ),
          if (extra case final extra?)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(inset, 4, 12, 0),
              child: extra,
            ),
          if (word case final word?)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(inset, 8, 12, 0),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: word,
              ),
            ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
