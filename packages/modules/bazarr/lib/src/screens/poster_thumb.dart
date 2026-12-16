library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import 'bazarr_source.dart';

const posterWidth = 48.0;

class PosterThumb extends StatelessWidget {
  const PosterThumb({
    required this.source,
    required this.image,
    required this.title,
    super.key,
  });

  final BazarrSource source;

  final MediaImage? image;

  final String title;

  @override
  Widget build(BuildContext context) {
    final placeholder = ArtworkPlaceholder(title: title);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: posterWidth,
          height: posterWidth * 1.5,
          child: ValueListenableBuilder<bool>(
            valueListenable: source.postersRefused,
            builder: (context, refused, _) {
              final loader = source.artwork;
              final picture = image;
              if (refused || loader == null || picture == null) {
                return placeholder;
              }
              final provider = artworkImageOf(context, loader, picture);
              if (provider == null) return placeholder;
              return Image(
                image: ResizeImage(
                  provider,
                  width: (posterWidth * MediaQuery.devicePixelRatioOf(context))
                      .ceil(),
                  policy: ResizeImagePolicy.fit,
                ),
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                excludeFromSemantics: true,
                gaplessPlayback: true,
                frameBuilder: (context, child, frame, sync) =>
                    frame == null && !sync ? placeholder : child,
                errorBuilder: (context, error, stackTrace) {
                  if (error is ArtworkException && error.refused) {
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => source.postersRefused.value = true,
                    );
                  }
                  return placeholder;
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class PosterHint extends StatelessWidget {
  const PosterHint({required this.source, super.key});

  final BazarrSource source;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: source.postersRefused,
    builder: (context, refused, _) {
      if (!refused) return const SizedBox.shrink();
      final theme = Theme.of(context);
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.image_not_supported_outlined,
              size: MediaQuery.textScalerOf(context).scale(16),
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  BazarrLocalizations.of(context).postersRefused,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
