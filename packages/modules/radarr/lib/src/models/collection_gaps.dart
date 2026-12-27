library;

import 'package:core/core.dart';

import 'collection_record.dart';

const collectionGapLimit = 20;

List<CollectionGap> collectionGaps(List<MovieCollection> collections) {
  final gaps = <CollectionGap>[];
  for (final collection in collections) {
    final held = collection.inLibrary;
    final missing = collection.missing;
    if (held == 0 || missing.isEmpty) continue;
    final next = _earliest(missing);
    gaps.add(
      CollectionGap(
        collectionTmdbId: collection.tmdbId,
        collectionTitle: collection.title,
        held: held,
        total: collection.movies.length,
        next: CollectionGapMovie(
          tmdbId: next.tmdbId,
          title: next.title,
          year: next.year,
          status: next.status,
          images: next.images,
        ),
      ),
    );
  }
  gaps.sort((a, b) {
    final byHeld = b.held.compareTo(a.held);
    if (byHeld != 0) return byHeld;
    final byTitle = a.collectionTitle.toLowerCase().compareTo(
      b.collectionTitle.toLowerCase(),
    );
    if (byTitle != 0) return byTitle;
    return a.collectionTmdbId.compareTo(b.collectionTmdbId);
  });
  return gaps.take(collectionGapLimit).toList();
}

CollectionMovie _earliest(List<CollectionMovie> movies) {
  var best = movies.first;
  for (final movie in movies.skip(1)) {
    final year = movie.year;
    final bestYear = best.year;
    final earlier = switch ((year, bestYear)) {
      (final int a, final int b) =>
        a < b || (a == b && movie.tmdbId < best.tmdbId),
      (int(), null) => true,
      (null, int()) => false,
      _ => movie.tmdbId < best.tmdbId,
    };
    if (earlier) best = movie;
  }
  return best;
}
