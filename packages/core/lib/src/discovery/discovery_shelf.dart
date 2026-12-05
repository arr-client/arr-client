import '../models/discovery_media_type.dart';
import '../models/media_image.dart';

enum DiscoveryShelfKind {
  missedIt,
  upcoming,
  becauseYouHave,
  becauseYouWatched,
}

final class DiscoverySeed {
  const DiscoverySeed({required this.title, this.tmdbId, this.tvdbId});

  final String title;

  final int? tmdbId;

  final int? tvdbId;
}

final class DiscoveryShelfSpec {
  const DiscoveryShelfSpec({
    required this.id,
    required this.kind,
    this.seeds = const [],
  });

  final String id;

  final DiscoveryShelfKind kind;

  final List<DiscoverySeed> seeds;

  @override
  bool operator ==(Object other) =>
      other is DiscoveryShelfSpec &&
      other.id == id &&
      other.kind == kind &&
      other.seeds.length == seeds.length &&
      [for (final seed in other.seeds) seed.tmdbId].join(',') ==
          [for (final seed in seeds) seed.tmdbId].join(',');

  @override
  int get hashCode =>
      Object.hash(id, kind, Object.hashAll([for (final s in seeds) s.tmdbId]));
}

final class DiscoveryEntry {
  const DiscoveryEntry({
    required this.tmdbId,
    required this.mediaType,
    required this.title,
    this.tvdbId,
    this.year,
    this.poster,
    this.becauseOf = const [],
  });

  final int tmdbId;

  final DiscoveryMediaType mediaType;

  final String title;

  final int? tvdbId;

  final int? year;

  final MediaImage? poster;

  final List<String> becauseOf;

  DiscoveryEntry because(List<String> titles) => DiscoveryEntry(
    tmdbId: tmdbId,
    mediaType: mediaType,
    title: title,
    tvdbId: tvdbId,
    year: year,
    poster: poster,
    becauseOf: titles,
  );
}

final class DiscoveryHoldings {
  const DiscoveryHoldings({this.tmdbIds = const {}, this.tvdbIds = const {}});

  final Set<int> tmdbIds;

  final Set<int> tvdbIds;

  bool holds(DiscoveryEntry entry) =>
      tmdbIds.contains(entry.tmdbId) ||
      (entry.tvdbId != null && tvdbIds.contains(entry.tvdbId));
}
