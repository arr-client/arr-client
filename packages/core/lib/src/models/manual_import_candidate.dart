import 'item_ref.dart';
import 'json_object.dart';
import 'language.dart';
import 'media_image.dart';
import 'quality.dart';

final class ManualImportCandidate {
  const ManualImportCandidate({
    required this.path,
    required this.size,
    required this.rawJson,
    this.downloadId,
    this.matchedRef,
    this.albumId,
    this.albumReleaseId,
    this.bookId,
    this.quality,
    this.episodeIds = const [],
    this.trackIds = const [],
    this.languages = const [],
    this.rejections = const [],
    this.selected = false,
    this.images = const [],
  });

  final String path;

  final int size;

  final String? downloadId;

  final ItemRef? matchedRef;

  final List<MediaImage> images;

  final List<int> episodeIds;

  final int? albumId;

  final int? albumReleaseId;

  final List<int> trackIds;

  final int? bookId;

  final Quality? quality;

  final List<Language> languages;

  final List<String> rejections;

  final bool selected;

  final JsonObject rawJson;
}
