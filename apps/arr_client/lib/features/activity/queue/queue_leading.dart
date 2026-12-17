import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../artwork/row_thumbnail.dart';
import 'queue_labels.dart';

StateLeading queueLeading(
  BuildContext context, {
  required String instanceId,
  required QueueItem item,
  required List<MediaImage> images,
  required String name,
}) => StateLeading(
  thumbnail: switch (item) {
    QueueItem(album: != null) => CoverThumbnail(
      instanceId: instanceId,
      images: images,
    ),
    QueueItem(book: != null) => PosterThumbnail(
      instanceId: instanceId,
      kind: MediaKind.book,
      images: images,
    ),
    _ => EpisodeThumbnail(instanceId: instanceId, images: images, title: name),
  },
  badge: StateBadge.item(context, queueItemState(item), announce: false),
);
