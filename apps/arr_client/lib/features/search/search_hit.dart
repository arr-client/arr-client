library;

import 'package:core/core.dart';

final class SearchHit {
  const SearchHit._({
    required this.kind,
    required this.title,
    required this.externalIds,
    required this.year,
    required this.parentTitle,
    required this.overview,
    required this.images,
    required this.artworkInstanceId,
    required this.existingRefs,
    required this.sourceByInstance,
    required this.discovered,
    required this.facts,
  });

  factory SearchHit.fromLookup(String instanceId, AddCandidate candidate) =>
      SearchHit._(
        kind: candidate.kind,
        title: candidate.title,
        externalIds: candidate.externalIds,
        year: candidate.year,
        parentTitle: candidate.parentTitle,
        overview: candidate.overview,
        images: candidate.images,
        artworkInstanceId: candidate.images.isEmpty ? null : instanceId,
        existingRefs: candidate.existingRefs,
        sourceByInstance: candidate.sourceByInstance,
        discovered: const {},
        facts: candidate.facts,
      );

  factory SearchHit.fromDiscovery(String instanceId, DiscoveryTitle found) =>
      SearchHit._(
        kind: switch (found.mediaType) {
          DiscoveryMediaType.movie => MediaKind.movie,
          DiscoveryMediaType.series => MediaKind.series,
        },
        title: found.title,
        externalIds: ExternalIds(tmdbId: found.tmdbId, tvdbId: found.tvdbId),
        year: found.year,
        parentTitle: null,
        overview: null,
        images: [?found.poster],
        artworkInstanceId: found.poster == null ? null : instanceId,
        existingRefs: const [],
        sourceByInstance: const {},
        discovered: {instanceId: found},
        facts: const CandidateFacts(),
      );

  final MediaKind kind;
  final String title;
  final ExternalIds externalIds;
  final int? year;
  final String? parentTitle;
  final String? overview;
  final List<MediaImage> images;

  final String? artworkInstanceId;

  final List<ItemRef> existingRefs;

  final Map<String, JsonObject> sourceByInstance;

  final Map<String, DiscoveryTitle> discovered;

  final CandidateFacts facts;

  bool get canAdd => sourceByInstance.isNotEmpty;

  AddCandidate get candidate => AddCandidate(
    kind: kind,
    title: title,
    externalIds: externalIds,
    year: year,
    parentTitle: parentTitle,
    overview: overview,
    images: images,
    existingRefs: existingRefs,
    sourceByInstance: sourceByInstance,
    facts: facts,
  );

  bool isSameTitle(SearchHit other) {
    if (kind != other.kind) return false;
    final mine = externalIds;
    final theirs = other.externalIds;
    bool shared(Object? a, Object? b) => a != null && a == b;
    return switch (kind) {
      MediaKind.movie => shared(mine.tmdbId, theirs.tmdbId),
      MediaKind.series =>
        mine.tvdbId != null && theirs.tvdbId != null
            ? mine.tvdbId == theirs.tvdbId
            : shared(mine.tmdbId, theirs.tmdbId),
      MediaKind.artist ||
      MediaKind.album => shared(mine.musicBrainzId, theirs.musicBrainzId),
      MediaKind.author ||
      MediaKind.book ||
      MediaKind.episode ||
      MediaKind.track => false,
    };
  }

  SearchHit mergedWith(SearchHit other) {
    final mine = externalIds;
    final theirs = other.externalIds;
    bool served(List<MediaImage> images) =>
        images.any((image) => image.instancePath != null);
    final keepImages =
        images.isNotEmpty && (served(images) || !served(other.images));
    return SearchHit._(
      kind: kind,
      title: title,
      externalIds: ExternalIds(
        tmdbId: mine.tmdbId ?? theirs.tmdbId,
        tvdbId: mine.tvdbId ?? theirs.tvdbId,
        imdbId: mine.imdbId ?? theirs.imdbId,
        musicBrainzId: mine.musicBrainzId ?? theirs.musicBrainzId,
        foreignId: mine.foreignId ?? theirs.foreignId,
      ),
      year: year ?? other.year,
      parentTitle: parentTitle ?? other.parentTitle,
      overview: overview ?? other.overview,
      images: keepImages ? images : other.images,
      artworkInstanceId: keepImages
          ? artworkInstanceId
          : other.artworkInstanceId,
      existingRefs: [
        ...existingRefs,
        for (final ref in other.existingRefs)
          if (!existingRefs.any((own) => own.instanceId == ref.instanceId)) ref,
      ],
      sourceByInstance: {...other.sourceByInstance, ...sourceByInstance},
      discovered: {...other.discovered, ...discovered},
      facts: facts.isEmpty ? other.facts : facts,
    );
  }
}

List<SearchHit> mergeHits(List<SearchHit> shown, Iterable<SearchHit> arrived) {
  final hits = [...shown];
  for (final hit in arrived) {
    final at = hits.indexWhere((other) => other.isSameTitle(hit));
    if (at < 0) {
      hits.add(hit);
    } else {
      hits[at] = hits[at].mergedWith(hit);
    }
  }
  return hits;
}
