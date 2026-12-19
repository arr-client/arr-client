import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'artwork_image_of.dart';
import 'artwork_placeholder.dart';
import 'sized_failures.dart';

class ArtworkPoster extends StatelessWidget {
  const ArtworkPoster({
    required this.kind,
    required this.images,
    required this.artwork,
    required this.width,
    this.title,
    this.full = false,
    this.initials = false,
    this.icon,
    this.detail,
    this.typographic = false,
    this.fade = false,
    super.key,
  });

  final MediaKind kind;

  final List<MediaImage> images;

  final ArtworkLoader? artwork;

  final double width;

  final String? title;

  final bool full;

  final bool initials;

  final IconData? icon;

  final String? detail;

  final bool typographic;

  final bool fade;

  static const _step = 64;

  static const fadeDuration = Duration(milliseconds: 150);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final name = title;
    final placeholder = name != null && typographic
        ? ArtworkPlaceholder(title: name, detail: detail, typographic: true)
        : name != null &&
              (initials ||
                  kind == MediaKind.series ||
                  kind == MediaKind.episode)
        ? ArtworkPlaceholder(title: name)
        : ColoredBox(
            color: colors.surfaceContainerHighest,
            child: ExcludeSemantics(
              child: Center(
                child: Icon(
                  icon ??
                      switch (kind) {
                        MediaKind.series ||
                        MediaKind.episode => Icons.theaters_outlined,
                        MediaKind.artist ||
                        MediaKind.album ||
                        MediaKind.track => Icons.album_outlined,
                        MediaKind.author ||
                        MediaKind.book => Icons.book_outlined,
                        MediaKind.movie => Icons.movie_outlined,
                      },
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          );
    final picture =
        images
            .where((image) => image.type == MediaImageType.poster)
            .firstOrNull ??
        images
            .where((image) => image.type == MediaImageType.cover)
            .firstOrNull ??
        images
            .where((image) => image.type == MediaImageType.headshot)
            .firstOrNull;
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
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded) return child;
          if (!fade || MediaQuery.disableAnimationsOf(context)) {
            return frame == null ? placeholder : child;
          }
          return Stack(
            fit: StackFit.expand,
            children: [
              placeholder,
              AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: fadeDuration,
                child: child,
              ),
            ],
          );
        },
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
