import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'artwork_image_of.dart';
import 'artwork_placeholder.dart';
import 'sized_failures.dart';

class ArtworkThumbnail extends StatelessWidget {
  const ArtworkThumbnail({
    required this.images,
    required this.artwork,
    required this.title,
    this.width = 96,
    this.aspectRatio = 16 / 9,
    super.key,
  });

  final List<MediaImage> images;

  final ArtworkLoader? artwork;

  final String title;

  final double width;

  final double aspectRatio;

  static const _order = [
    MediaImageType.screenshot,
    MediaImageType.clearlogo,
    MediaImageType.poster,
  ];

  static const _step = 64;

  @override
  Widget build(BuildContext context) {
    final loader = artwork;
    final pixels = width * MediaQuery.devicePixelRatioOf(context);
    final decoded = (pixels / _step).ceil() * _step;
    final candidates = <_Candidate>[
      if (loader != null)
        for (final type in _order)
          for (final image in images.where((image) => image.type == type))
            for (final shown in [?sizedFileOf(loader, image, pixels), image])
              if (artworkImageOf(context, loader, shown) case final source?)
                _Candidate(
                  ResizeImage(
                    source,
                    width: decoded,
                    policy: ResizeImagePolicy.fit,
                  ),
                  type,
                  loader: loader,
                  sized: shown == image ? null : shown,
                ),
    ];
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        child: AspectRatio(
          aspectRatio: aspectRatio,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: _Layer(
              candidates: candidates,
              fallback: ArtworkPlaceholder(title: title),
            ),
          ),
        ),
      ),
    );
  }
}

class _Candidate {
  const _Candidate(this.image, this.type, {required this.loader, this.sized});

  final ResizeImage image;
  final MediaImageType type;
  final ArtworkLoader loader;
  final MediaImage? sized;
}

class _Layer extends StatelessWidget {
  const _Layer({required this.candidates, required this.fallback});

  final List<_Candidate> candidates;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    if (candidates.isEmpty) return fallback;
    final candidate = candidates.first;
    final logo = candidate.type == MediaImageType.clearlogo;
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: logo ? colors.surfaceContainerHighest : colors.surface,
      child: Padding(
        padding: EdgeInsets.all(logo ? 6 : 0),
        child: Image(
          image: candidate.image,
          fit: logo ? BoxFit.contain : BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          excludeFromSemantics: true,
          gaplessPlayback: true,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
              frame == null && !wasSynchronouslyLoaded ? fallback : child,
          errorBuilder: (context, error, stackTrace) {
            unawaited(candidate.image.evict());
            if (candidate.sized case final sized?) {
              rememberSizedFailure(candidate.loader, sized);
            }
            return _Layer(
              candidates: candidates.sublist(1),
              fallback: fallback,
            );
          },
        ),
      ),
    );
  }
}
