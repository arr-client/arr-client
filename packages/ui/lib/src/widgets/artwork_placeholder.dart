import 'package:material_ui/material_ui.dart';

import '../theme/cinema_colors.dart';

String artworkInitials(String title) {
  final words = RegExp(
    r'[\p{L}\p{N}]+',
    unicode: true,
  ).allMatches(title).map((match) => match[0]!).take(2);
  return words
      .map((word) => String.fromCharCode(word.runes.first).toUpperCase())
      .join();
}

class ArtworkPlaceholder extends StatelessWidget {
  const ArtworkPlaceholder({
    required this.title,
    this.detail,
    this.typographic = false,
    super.key,
  });

  final String title;

  final String? detail;

  final bool typographic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final pairs = [
      (colors.primaryContainer, colors.onPrimaryContainer),
      (colors.secondaryContainer, colors.onSecondaryContainer),
      (colors.tertiaryContainer, colors.onTertiaryContainer),
    ];
    final pick = title.runes.fold<int>(0, (sum, rune) => sum + rune);
    final (background, foreground) = pairs[pick % pairs.length];
    final initials = artworkInitials(title);
    return ExcludeSemantics(
      child: ColoredBox(
        color: background,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxHeight < _smallest) {
              return const SizedBox.expand();
            }
            if (typographic &&
                constraints.maxHeight >= _typeSmallest &&
                constraints.maxWidth >= _typeSmallest) {
              return _typeTile(context, constraints, foreground);
            }
            return Center(child: _letters(context, initials, foreground));
          },
        ),
      ),
    );
  }

  static const _smallest = 32.0;

  static const _typeSmallest = 64.0;

  static const _bar = 2.0;

  static const _gap = 8.0;

  Widget _typeTile(
    BuildContext context,
    BoxConstraints constraints,
    Color foreground,
  ) {
    final theme = Theme.of(context);
    final width = constraints.maxWidth - 2 * _gap;
    final note = detail;
    return Stack(
      fit: StackFit.expand,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            _gap,
            _bar + _gap,
            _gap,
            _gap,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.topStart,
            child: SizedBox(
              width: width,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.start,
                    textScaler: TextScaler.noScaling,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (note != null && note.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.start,
                      textScaler: TextScaler.noScaling,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: foreground,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        PositionedDirectional(
          top: 0,
          start: 0,
          end: 0,
          height: _bar,
          child: ColoredBox(color: CinemaColors.of(context).accent),
        ),
      ],
    );
  }

  Widget _letters(BuildContext context, String initials, Color foreground) {
    final theme = Theme.of(context);
    return initials.isEmpty
        ? Icon(Icons.theaters_outlined, color: foreground)
        : Padding(
            padding: const EdgeInsets.all(4),
            child: FittedBox(
              child: Text(
                initials,
                textScaler: TextScaler.noScaling,
                style: theme.textTheme.titleMedium?.copyWith(color: foreground),
              ),
            ),
          );
  }
}
