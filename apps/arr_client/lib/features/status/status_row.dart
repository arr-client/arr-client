library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

typedef RowColors = ({Color container, Color onContainer, Color accent});

RowColors serviceColors(ServiceStatusColor tone) => (
  container: tone.container,
  onContainer: tone.onContainer,
  accent: tone.accent,
);

RowColors stateColors(StateTone tone) => (
  container: tone.container,
  onContainer: tone.onContainer,
  accent: tone.accent,
);

class StatusRow extends StatelessWidget {
  const StatusRow({
    required this.colors,
    required this.icon,
    required this.word,
    this.title,
    this.lines = const [],
    this.bar,
    this.barLabel,
    this.barValue,
    this.action,
    this.sentence,
    this.onTap,
    super.key,
  });

  final RowColors colors;
  final IconData icon;
  final String word;
  final String? title;
  final List<String> lines;
  final double? bar;
  final String? barLabel;
  final String? barValue;
  final Widget? action;
  final String? sentence;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final padded = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colors.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  word,
                  style: text.labelLarge?.copyWith(
                    color: colors.onContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (title case final heading?) ...[
                  const SizedBox(height: 2),
                  Text(
                    heading,
                    style: text.bodyLarge?.copyWith(color: colors.onContainer),
                  ),
                ],
                for (final line in lines)
                  Text(
                    line,
                    style: text.bodyMedium?.copyWith(color: colors.onContainer),
                  ),
                if (bar != null) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: bar,
                      minHeight: 8,
                      color: colors.accent,
                      backgroundColor: colors.onContainer.withValues(
                        alpha: 0.18,
                      ),
                      semanticsLabel: barLabel,
                      semanticsValue: barValue,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    final content = onTap == null
        ? padded
        : InkWell(onTap: onTap, child: padded);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: colors.container,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              container: true,
              button: onTap != null,
              onTap: onTap,
              label: sentence,
              excludeSemantics: sentence != null,
              child: sentence == null
                  ? MergeSemantics(child: content)
                  : content,
            ),
            if (action != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 4, bottom: 4),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: action,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
