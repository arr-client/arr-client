import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';

class EpisodeThumbnail extends ConsumerWidget {
  const EpisodeThumbnail({
    required this.instanceId,
    required this.images,
    required this.title,
    this.width = 72,
    super.key,
  });

  final String instanceId;
  final List<MediaImage> images;

  final String title;

  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ArtworkThumbnail(
    images: images,
    artwork: ref.watch(scopeProvider)?.instance(instanceId)?.context.artwork,
    title: title,
    width: width,
  );
}

class PosterThumbnail extends ConsumerWidget {
  const PosterThumbnail({
    required this.instanceId,
    required this.kind,
    required this.images,
    this.title,
    this.width = 40,
    super.key,
  });

  final String instanceId;
  final MediaKind kind;
  final List<MediaImage> images;
  final String? title;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SizedBox(
    width: width,
    height: width * 1.5,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: ArtworkPoster(
        kind: kind,
        images: images,
        artwork: ref
            .watch(scopeProvider)
            ?.instance(instanceId)
            ?.context
            .artwork,
        width: width,
        title: title,
      ),
    ),
  );
}
