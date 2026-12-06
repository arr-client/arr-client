library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';

final class Part {
  const Part({
    required this.label,
    required this.count,
    required this.icon,
    required this.tone,
    required this.share,
    this.open,
    this.openLabel,
  });

  final VoidCallback? open;
  final String? openLabel;
  final String label;
  final int count;
  final IconData icon;
  final StateTone tone;
  final String share;
}

class CompositionChart extends StatelessWidget {
  const CompositionChart({required this.parts, super.key});

  final List<Part> parts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = parts.fold(0, (sum, part) => sum + part.count);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 16,
            child: total == 0
                ? ColoredBox(color: theme.colorScheme.surfaceContainerHighest)
                : Row(
                    children: [
                      for (final part in parts)
                        if (part.count > 0)
                          Expanded(
                            flex: part.count,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 2),
                              child: ColoredBox(color: part.tone.accent),
                            ),
                          ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 12),
        for (final part in parts)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _PartTile(part: part),
          ),
      ],
    );
  }
}

final class BarColumn {
  const BarColumn({
    required this.label,
    required this.outer,
    required this.inner,
  });

  final String label;
  final double outer;
  final double inner;
}

class TimeBars extends StatelessWidget {
  const TimeBars({
    required this.columns,
    required this.fill,
    required this.outlined,
    super.key,
  });

  final List<BarColumn> columns;
  final Color fill;
  final bool outlined;

  static const _height = 96.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final step = columns.length <= 7 ? 1 : (columns.length / 6).ceil();
    final dense = columns.length > 14;
    return Column(
      children: [
        SizedBox(
          height: _height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final column in columns)
                Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      widthFactor: dense ? 0.7 : 0.5,
                      heightFactor: column.outer.clamp(0, 1),
                      child: outlined
                          ? DecoratedBox(
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: scheme.onSurfaceVariant,
                                  width: dense ? 1 : 2,
                                ),
                                borderRadius: BorderRadius.circular(2),
                              ),
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: FractionallySizedBox(
                                  heightFactor: column.inner.clamp(0, 1),
                                  widthFactor: 1,
                                  child: ColoredBox(color: fill),
                                ),
                              ),
                            )
                          : DecoratedBox(
                              decoration: BoxDecoration(
                                color: fill,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Container(height: 1, color: scheme.outlineVariant),
        const SizedBox(height: 4),
        Row(
          children: [
            for (final (index, column) in columns.indexed)
              Expanded(
                child: index % step == 0
                    ? SizedBox(
                        height: MediaQuery.textScalerOf(context).scale(20),
                        child: OverflowBox(
                          maxWidth: 64,
                          child: Text(
                            column.label,
                            maxLines: 1,
                            softWrap: false,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
          ],
        ),
      ],
    );
  }
}

class _PartTile extends StatelessWidget {
  const _PartTile({required this.part});

  final Part part;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final open = part.open;
    final value = strings.statsShare(part.count, part.share);
    final tile = Material(
      color: part.tone.container,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: part.tone.onContainer),
              child: Row(
                children: [
                  Icon(
                    part.icon,
                    size: MediaQuery.textScalerOf(context).scale(20),
                    color: part.tone.accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: Text(part.label, style: theme.textTheme.titleMedium),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 2,
                    child: Text(
                      value,
                      style: theme.textTheme.titleMedium,
                      textAlign: TextAlign.end,
                    ),
                  ),
                  if (open != null)
                    Icon(Icons.chevron_right, color: part.tone.onContainer),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (open == null) return MergeSemantics(child: tile);
    return Semantics(
      container: true,
      button: true,
      label: part.openLabel ?? part.label,
      value: value,
      onTap: open,
      excludeSemantics: true,
      child: tile,
    );
  }
}
