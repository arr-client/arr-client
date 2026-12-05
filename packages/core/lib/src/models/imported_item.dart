import 'item_ref.dart';
import 'media_image.dart';
import 'quality.dart';

final class ImportedItem {
  const ImportedItem({
    required this.title,
    required this.importedAt,
    this.itemRef,
    this.quality,
    this.images = const [],
  });

  final ItemRef? itemRef;

  final String title;

  final DateTime importedAt;

  final Quality? quality;

  final List<MediaImage> images;
}
