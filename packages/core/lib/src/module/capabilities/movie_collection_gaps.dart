import '../../models/media_image.dart';
import '../../models/movie_status.dart';
import '../service_result.dart';
import 'library_provider.dart';

final class CollectionGapMovie {
  const CollectionGapMovie({
    required this.tmdbId,
    required this.title,
    required this.status,
    this.year,
    this.images = const [],
  });

  final int tmdbId;

  final String title;

  final int? year;

  final MovieStatus status;

  final List<MediaImage> images;
}

final class CollectionGap {
  const CollectionGap({
    required this.collectionTmdbId,
    required this.collectionTitle,
    required this.held,
    required this.total,
    required this.next,
  });

  final int collectionTmdbId;

  final String collectionTitle;

  final int held;

  final int total;

  final CollectionGapMovie next;
}

abstract interface class MovieCollectionGaps implements LibraryProvider {
  ServiceResult<List<CollectionGap>> unfinishedCollections();
}
