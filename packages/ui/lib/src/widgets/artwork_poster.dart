import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'artwork_image_of.dart';
import 'artwork_placeholder.dart';
import 'sized_failures.dart';

/// The poster or cover of a title, or a placeholder where there is none to
/// load. It fills the space it is given and is decoded at about that size.
class ArtworkPoster extends StatelessWidget {
  /// Creates an [ArtworkPoster].
  const ArtworkPoster({
    required this.kind,
    required this.images,
    required this.artwork,
    required this.width,
    this.title,
    this.full = false,
    super.key,
  });

  /// What the title is, which chooses the placeholder's icon.
  final MediaKind kind;

  /// The title's artwork, of which the poster or else the cover is shown.
  final List<MediaImage> images;

  /// Loads [images]: that of the instance they are from. Without it the
  /// placeholder is shown.
  final ArtworkLoader? artwork;

  /// About how wide it is shown, in logical pixels.
  final double width;

  final String? title;

  final bool full;

  /// Decoded widths come in steps, so that a small change of layout does not
  /// decode everything again.
  static const _step = 64;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final name = title;
    final placeholder =
        name != null && (kind == MediaKind.series || kind == MediaKind.episode)
        ? ArtworkPlaceholder(title: name)
        : ColoredBox(
            color: colors.surfaceContainerHighest,
            child: ExcludeSemantics(
              child: Center(
                child: Icon(switch (kind) {
                  MediaKind.series ||
                  MediaKind.episode => Icons.theaters_outlined,
                  MediaKind.artist ||
                  MediaKind.album ||
                  MediaKind.track => Icons.album_outlined,
                  MediaKind.author || MediaKind.book => Icons.book_outlined,
                  MediaKind.movie => Icons.movie_outlined,
                }, color: colors.onSurfaceVariant),
              ),
            ),
          );
    final picture =
        images
            .where((image) => image.type == MediaImageType.poster)
            .firstOrNull ??
        images.where((image) => image.type == MediaImageType.cover).firstOrNull;
    final loader = artwork;
    final pixels = width * MediaQuery.devicePixelRatioOf(context);
    final sized = full || picture == null || loader == null
        ? null
        : sizedFileOf(loader, picture, pixels);
    final wanted = [?sized, ?picture];
    Widget layer(BuildContext context, int index) {
      if (loader == null || index >= wanted.length) return placeholder;
      final source = artworkImageOf(context, loader, wanted[index]);
      if (source == null) return layer(context, index + 1);
      final image = ResizeImage(
        source,
        width: (pixels / _step).ceil() * _step,
        policy: ResizeImagePolicy.fit,
      );
      return Image(
        image: image,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        excludeFromSemantics: true,
        gaplessPlayback: true,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
            frame == null && !wasSynchronouslyLoaded ? placeholder : child,
        errorBuilder: (context, error, stackTrace) {
          unawaited(image.evict());
          if (wanted[index] == sized && sized != null) {
            rememberSizedFailure(loader, sized);
          }
          return layer(context, index + 1);
        },
      );
    }

    return layer(context, 0);
  }
}
