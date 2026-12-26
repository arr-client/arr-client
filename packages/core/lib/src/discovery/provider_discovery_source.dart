import '../models/availability.dart';
import '../models/discovery_category.dart';
import '../models/discovery_facet.dart';
import '../models/discovery_media_type.dart';
import '../models/discovery_ref.dart';
import '../models/discovery_title.dart';
import '../models/request_status.dart';
import '../models/result_page.dart';
import '../module/capabilities/discovery_provider.dart';
import '../module/capabilities/request_provider.dart';
import '../module/module_route.dart';
import '../module/result.dart';
import '../module/service_failure.dart';
import '../module/service_result.dart';
import 'discovery_logic.dart';
import 'discovery_shelf.dart';
import 'discovery_source.dart';

final class ProviderDiscoverySource implements DiscoverySource {
  ProviderDiscoverySource(
    this._provider, {
    this._requests,
    this.mediaType = DiscoveryMediaType.series,
  });

  final DiscoveryProvider _provider;

  final RequestProvider? _requests;

  final DiscoveryMediaType mediaType;

  @override
  String get id => 'provider:$instanceId';

  @override
  String get instanceId => _provider.entryRoute().instanceId;

  @override
  List<DiscoveryShelfSpec> shelves(List<DiscoverySeed> library) {
    final seeds = pickSeeds(library);
    return [
      const DiscoveryShelfSpec(id: 'missed', kind: DiscoveryShelfKind.missedIt),
      const DiscoveryShelfSpec(
        id: 'upcoming',
        kind: DiscoveryShelfKind.upcoming,
      ),
      if (seeds.isNotEmpty)
        DiscoveryShelfSpec(
          id: 'because-you-have',
          kind: DiscoveryShelfKind.becauseYouHave,
          seeds: seeds,
        ),
    ];
  }

  @override
  ServiceResult<List<DiscoveryEntry>> load(DiscoveryShelfSpec spec) =>
      switch (spec.kind) {
        DiscoveryShelfKind.missedIt => _missed(),
        DiscoveryShelfKind.upcoming => _upcoming(),
        DiscoveryShelfKind.becauseYouHave => _because(spec.seeds),
        DiscoveryShelfKind.becauseYouWatched => Future.value(const Ok([])),
        DiscoveryShelfKind.facet => _browse(spec.facet),
      };

  @override
  ServiceResult<List<DiscoveryFacet>> facets() async {
    final movies = mediaType == DiscoveryMediaType.movie;
    final own = movies ? knownStudios : knownNetworks;
    return switch (await _provider.genres(mediaType)) {
      Ok(:final value) => Ok([...value, ...own]),
      Err(:final error) => Err(error),
    };
  }

  ServiceResult<List<DiscoveryEntry>> _browse(DiscoveryFacet? facet) async {
    if (facet == null) return const Ok([]);
    final answer = await _provider.browse(mediaType, facet);
    return switch (answer) {
      Ok(:final value) => Ok(_titles(value)),
      Err(:final error) => Err(error),
    };
  }

  ServiceResult<List<DiscoveryEntry>> _missed() async {
    final answers = await Future.wait([
      _provider.discover(DiscoveryCategory.trending),
      _provider.discover(
        mediaType == DiscoveryMediaType.movie
            ? DiscoveryCategory.popularMovies
            : DiscoveryCategory.popularSeries,
      ),
    ]);
    return _combined(answers, mergeShelves);
  }

  ServiceResult<List<DiscoveryEntry>> _upcoming() async {
    final answer = await _provider.discover(
      mediaType == DiscoveryMediaType.movie
          ? DiscoveryCategory.upcomingMovies
          : DiscoveryCategory.upcomingSeries,
    );
    return switch (answer) {
      Ok(:final value) => Ok(_titles(value)),
      Err(:final error) => Err(error),
    };
  }

  ServiceResult<List<DiscoveryEntry>> _because(
    List<DiscoverySeed> seeds,
  ) async {
    final answers = await Future.wait([
      for (final seed in seeds) _related(seed),
    ]);
    final read = <(DiscoverySeed, List<DiscoveryEntry>)>[];
    ServiceFailure? failure;
    var understood = false;
    for (final answer in answers) {
      switch (answer) {
        case Ok(value: (final seed, final entries)):
          understood = true;
          read.add((seed, entries));
        case Ok():
          understood = true;
        case Err(:final error):
          failure ??= error;
      }
    }
    if (!understood && failure != null) return Err(failure);
    return Ok(rankByRecommenders(read));
  }

  Future<Result<(DiscoverySeed, List<DiscoveryEntry>)?, ServiceFailure>>
  _related(DiscoverySeed seed) async {
    var resolved = seed;
    if (seed.tmdbId == null) {
      switch (await _provider.search(seed.title)) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          final named = value.items
              .where(
                (title) =>
                    title.mediaType == mediaType &&
                    sameTitleAndYear(
                      title.title,
                      title.year,
                      seed.title,
                      seed.year,
                    ) &&
                    !(title.tvdbId != null &&
                        seed.tvdbId != null &&
                        title.tvdbId != seed.tvdbId),
              )
              .toList();
          final match =
              named
                  .where(
                    (title) =>
                        seed.tvdbId != null && title.tvdbId == seed.tvdbId,
                  )
                  .firstOrNull ??
              (named.length == 1 ? named.single : null);
          if (match == null) return const Ok(null);
          resolved = DiscoverySeed(
            title: seed.title,
            tmdbId: match.tmdbId,
            tvdbId: seed.tvdbId,
            year: seed.year,
          );
      }
    }
    final answer = await _provider.related(
      DiscoveryRef(mediaType: mediaType, tmdbId: resolved.tmdbId!),
    );
    return switch (answer) {
      Ok(:final value) => Ok((resolved, _titles(value))),
      Err(:final error) => Err(error),
    };
  }

  Result<List<DiscoveryEntry>, ServiceFailure> _combined(
    List<Result<ResultPage<DiscoveryTitle>, ServiceFailure>> answers,
    List<DiscoveryEntry> Function(List<List<DiscoveryEntry>>) merge,
  ) {
    final lists = <List<DiscoveryEntry>>[];
    ServiceFailure? failure;
    for (final answer in answers) {
      switch (answer) {
        case Ok(:final value):
          lists.add(_titles(value));
        case Err(:final error):
          failure ??= error;
      }
    }
    if (lists.isEmpty && failure != null) return Err(failure);
    return Ok(merge(lists));
  }

  List<DiscoveryEntry> _titles(ResultPage<DiscoveryTitle> page) => [
    for (final title in page.items)
      if (title.mediaType == mediaType &&
          title.availability != Availability.available)
        DiscoveryEntry(
          tmdbId: title.tmdbId,
          mediaType: title.mediaType,
          title: title.title,
          tvdbId: title.tvdbId,
          year: title.year,
          poster: title.poster,
          rating: title.rating,
          requested: _requested(title),
        ),
  ];

  bool _requested(DiscoveryTitle title) =>
      title.availability == Availability.pending ||
      title.availability == Availability.processing ||
      title.requestStatus == RequestStatus.pending ||
      title.requestStatus == RequestStatus.approved;

  DiscoveryTitle _title(DiscoveryEntry entry) => DiscoveryTitle(
    tmdbId: entry.tmdbId,
    mediaType: entry.mediaType,
    title: entry.title,
    availability: Availability.unknown,
    availability4k: Availability.unknown,
  );

  @override
  ModuleRoute? detailRoute(DiscoveryEntry entry) =>
      _provider.detailRoute(_title(entry));

  @override
  ModuleRoute? requestRoute(DiscoveryEntry entry) {
    final requests = _requests;
    if (requests == null || entry.requested) return null;
    return requests.requestRoute(_title(entry), is4k: false);
  }
}
