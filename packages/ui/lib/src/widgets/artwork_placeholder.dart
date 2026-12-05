import 'package:material_ui/material_ui.dart';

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
  const ArtworkPlaceholder({required this.title, super.key});

  final String title;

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
          builder: (context, constraints) => constraints.maxHeight < _smallest
              ? const SizedBox.expand()
              : Center(child: _letters(context, initials, foreground)),
        ),
      ),
    );
  }

  static const _smallest = 32.0;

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
