import '../models/discovery_facet.dart';
import '../models/discovery_media_type.dart';
import '../models/media_image.dart';
import 'discovery_logic.dart';

enum DiscoveryShelfKind {
  missedIt,
  upcoming,
  becauseYouHave,
  becauseYouWatched,
  facet,
}

final class DiscoverySeed {
  const DiscoverySeed({
    required this.title,
    this.tmdbId,
    this.tvdbId,
    this.year,
  });

  final String title;

  final int? year;

  final int? tmdbId;

  final int? tvdbId;
}

final class DiscoveryShelfSpec {
  const DiscoveryShelfSpec({
    required this.id,
    required this.kind,
    this.seeds = const [],
    this.facet,
  });

  final String id;

  final DiscoveryShelfKind kind;

  final List<DiscoverySeed> seeds;

  final DiscoveryFacet? facet;

  @override
  bool operator ==(Object other) =>
      other is DiscoveryShelfSpec &&
      other.id == id &&
      other.kind == kind &&
      other.facet == facet &&
      other.seeds.length == seeds.length &&
      [for (final seed in other.seeds) seed.tmdbId].join(',') ==
          [for (final seed in seeds) seed.tmdbId].join(',');

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    facet,
    Object.hashAll([for (final s in seeds) s.tmdbId]),
  );
}

final class DiscoveryEntry {
  const DiscoveryEntry({
    required this.tmdbId,
    required this.mediaType,
    required this.title,
    this.tvdbId,
    this.year,
    this.poster,
    this.rating,
    this.becauseOf = const [],
    this.requested = false,
  });

  final int tmdbId;

  final DiscoveryMediaType mediaType;

  final String title;

  final int? tvdbId;

  final int? year;

  final MediaImage? poster;

  final double? rating;

  final List<String> becauseOf;

  final bool requested;

  DiscoveryEntry because(List<String> titles) => DiscoveryEntry(
    tmdbId: tmdbId,
    mediaType: mediaType,
    title: title,
    tvdbId: tvdbId,
    year: year,
    poster: poster,
    rating: rating,
    becauseOf: titles,
    requested: requested,
  );
}

final class DiscoveryHoldings {
  const DiscoveryHoldings({
    this.tmdbIds = const {},
    this.tvdbIds = const {},
    this.titles = const {},
  });

  final Set<int> tmdbIds;

  final Set<int> tvdbIds;

  final Map<String, Set<int?>> titles;

  bool holds(DiscoveryEntry entry) {
    if (tmdbIds.contains(entry.tmdbId)) return true;
    if (entry.tvdbId != null && tvdbIds.contains(entry.tvdbId)) return true;
    final years = titles[normalizedTitle(entry.title)];
    if (years == null) return false;
    return entry.year == null ||
        years.contains(null) ||
        years.contains(entry.year);
  }
}
