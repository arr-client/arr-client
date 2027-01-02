import 'package:core/core.dart';

import '../api/seerr_api.dart';
import '../routes.dart';
import 'extras.dart';
import 'facts.dart';
import 'records.dart';
import 'search_people.dart';
import 'server.dart';
import 'standing.dart';

String _day(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

final class SeerrDiscoveryAdapter
    implements
        DiscoveryProvider,
        RankedDiscovery,
        TitleCast,
        PeopleSearch,
        PersonCreditsRead {
  SeerrDiscoveryAdapter(InstanceContext context)
    : _api = SeerrApi(context),
      _server = SeerrServer.of(context.instance.lastProbe),
      _instanceId = context.instance.id;

  final SeerrApi _api;
  final SeerrServer _server;
  final String _instanceId;

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> discover(
    DiscoveryCategory category, {
    int page = 1,
  }) => _page(switch (category) {
    DiscoveryCategory.trending => 'discover/trending',
    DiscoveryCategory.popularMovies => 'discover/movies',
    DiscoveryCategory.popularSeries => 'discover/tv',
    DiscoveryCategory.upcomingMovies => 'discover/movies/upcoming',
    DiscoveryCategory.upcomingSeries => 'discover/tv/upcoming',
  }, page);

  @override
  bool get ranksTitles => _server.ranksDiscovery;

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> ranked(
    DiscoveryMediaType mediaType,
    DiscoveryOrder order, {
    required DateTime today,
    int page = 1,
  }) {
    if (!_server.ranksDiscovery) return Future.value(const Err(Validation([])));
    final movies = mediaType == DiscoveryMediaType.movie;
    final since = DateTime(
      today.year,
      today.month,
      today.day - justReleasedDays,
    );
    final query = switch (order) {
      DiscoveryOrder.topRated => {
        'sortBy': ['vote_average.desc'],
        'voteCountGte': ['$rankedMinimumVotes'],
      },
      DiscoveryOrder.justReleased => {
        'sortBy': [
          movies ? 'primary_release_date.desc' : 'first_air_date.desc',
        ],
        movies ? 'primaryReleaseDateGte' : 'firstAirDateGte': [_day(since)],
        movies ? 'primaryReleaseDateLte' : 'firstAirDateLte': [_day(today)],
      },
    };
    return _page(
      'discover/${movies ? 'movies' : 'tv'}',
      page,
      query: query,
      fallback: mediaType,
    );
  }

  @override
  ServiceResult<List<DiscoveryFacet>> genres(DiscoveryMediaType mediaType) =>
      readRecords(
        _api,
        'genres/${wireName(mediaType)}',
        (object) => DiscoveryFacet(
          kind: DiscoveryFacetKind.genre,
          id: requireInt(object, 'id'),
          name: requireString(object, 'name'),
        ),
      );

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> browse(
    DiscoveryMediaType mediaType,
    DiscoveryFacet facet, {
    int page = 1,
  }) async {
    final movies = mediaType == DiscoveryMediaType.movie;
    final path = switch (facet.kind) {
      DiscoveryFacetKind.genre =>
        'discover/${movies ? 'movies' : 'tv'}/genre/${facet.id}',
      DiscoveryFacetKind.network when !movies =>
        'discover/tv/network/${facet.id}',
      DiscoveryFacetKind.studio when movies =>
        'discover/movies/studio/${facet.id}',
      _ => null,
    };
    if (path == null) return const Err(Validation([]));
    return _page(path, page, fallback: mediaType);
  }

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> search(
    String term, {
    int page = 1,
  }) async {
    if (term.trim().isEmpty) return const Err(Validation([]));
    return _page(
      'search',
      page,
      query: {
        'query': [term],
      },
    );
  }

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> related(
    DiscoveryRef ref, {
    int page = 1,
  }) => _page(
    '${wireName(ref.mediaType)}/${ref.tmdbId}/recommendations',
    page,
    fallback: ref.mediaType,
  );

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> similar(
    DiscoveryRef ref, {
    int page = 1,
  }) => _page(
    '${wireName(ref.mediaType)}/${ref.tmdbId}/similar',
    page,
    fallback: ref.mediaType,
  );

  ServiceResult<TitleCollection> collection(int id) async {
    final answer = await readRecord(
      _api,
      'collection/$id',
      (object) => (object: object, parts: asObjects(object['parts'])),
    );
    switch (answer) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final cacheImages = await _cacheImages(value.parts);
        return reading(
          () => TitleCollection(
            id: requireInt(value.object, 'id'),
            name: requireString(value.object, 'name'),
            overview: value.object['overview'] is String
                ? value.object['overview']! as String
                : null,
            parts: [
              for (final part in value.parts)
                discoveryTitle(
                  part,
                  mediaTypeOf(part['mediaType']) ?? DiscoveryMediaType.movie,
                  server: _server,
                  cacheImages: cacheImages,
                ),
            ],
          ),
        );
    }
  }

  ServiceResult<PersonDetail> person(int id) async {
    final answer = await readRecord(_api, 'person/$id', (object) => object);
    switch (answer) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final cacheImages = await _cacheImages([
          {'posterPath': value['profilePath']},
        ]);
        return reading(
          () => personDetail(value, server: _server, cacheImages: cacheImages),
        );
    }
  }

  ServiceResult<PersonCredits> credits(int id) async {
    final answer = await readRecord(
      _api,
      'person/$id/combined_credits',
      (object) => (
        cast: _titled(asObjects(object['cast'])),
        crew: _titled(asObjects(object['crew'])),
      ),
    );
    switch (answer) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final cacheImages = await _cacheImages([...value.cast, ...value.crew]);
        PersonCredit credit(JsonObject entry, String roleField) => PersonCredit(
          title: discoveryTitle(
            entry,
            mediaTypeOf(entry['mediaType'])!,
            server: _server,
            cacheImages: cacheImages,
          ),
          role:
              entry[roleField] is String &&
                  (entry[roleField]! as String).trim().isNotEmpty
              ? (entry[roleField]! as String).trim()
              : null,
        );
        return reading(
          () => PersonCredits(
            cast: [for (final entry in value.cast) credit(entry, 'character')],
            crew: [for (final entry in value.crew) credit(entry, 'job')],
          ),
        );
    }
  }

  @override
  ServiceResult<List<DiscoveryTitle>> creditsOf(int personId) async {
    switch (await credits(personId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        return Ok([
          for (final credit in [...value.cast, ...value.crew]) credit.title,
        ]);
    }
  }

  List<JsonObject> _titled(List<JsonObject> entries) => [
    for (final entry in entries)
      if (mediaTypeOf(entry['mediaType']) != null) entry,
  ];

  ServiceResult<HideRules> hiding() =>
      readRecord(_api, 'settings/public', hideRules);

  DiscoveryMediaType? _typeOf(
    JsonObject result,
    DiscoveryMediaType? fallback,
  ) =>
      result['mediaType'] == null ? fallback : mediaTypeOf(result['mediaType']);

  ServiceResult<ResultPage<DiscoveryTitle>> _page(
    String path,
    int page, {
    Map<String, List<String>> query = const {},
    DiscoveryMediaType? fallback,
  }) async => switch (await _pageWithPeople(
    path,
    page,
    query: query,
    fallback: fallback,
  )) {
    Err(:final error) => Err(error),
    Ok(:final value) => Ok(value.titles),
  };

  @override
  ServiceResult<DiscoverySearch> searchWithPeople(
    String term, {
    int page = 1,
  }) async {
    if (term.trim().isEmpty) return const Err(Validation([]));
    return _pageWithPeople(
      'search',
      page,
      query: {
        'query': [term],
      },
    );
  }

  ServiceResult<DiscoverySearch> _pageWithPeople(
    String path,
    int page, {
    Map<String, List<String>> query = const {},
    DiscoveryMediaType? fallback,
  }) async {
    final answer = await readRecord(
      _api,
      path,
      (object) {
        final all = asObjects(object['results']);
        return (
          results: [
            for (final result in all)
              if (_typeOf(result, fallback) != null) result,
          ],
          people: [
            for (final result in all)
              if (isPerson(result)) result,
          ],
          hasMore: page < requireInt(object, 'totalPages'),
        );
      },
      query: {
        ...query,
        'page': ['$page'],
      },
    );
    switch (answer) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final cacheImages = await _cacheImages([
          ...value.results,
          ...value.people,
        ], backdrop: true);
        return reading(
          () => DiscoverySearch(
            titles: ResultPage(
              items: [
                for (final result in value.results)
                  discoveryTitle(
                    result,
                    _typeOf(result, fallback)!,
                    server: _server,
                    cacheImages: cacheImages,
                  ),
              ],
              page: page,
              hasMore: value.hasMore,
            ),
            people: searchPeople(
              value.people,
              instanceId: _instanceId,
              server: _server,
              cacheImages: cacheImages,
            ),
          ),
        );
    }
  }

  @override
  ServiceResult<DiscoveryTitle> detail(DiscoveryRef ref) async =>
      switch (await _detail(ref, withViewer: false)) {
        Err(:final error) => Err(error),
        Ok(:final value) => Ok(value.title),
      };

  @override
  ServiceResult<TitleCastAndTrailer> castAndTrailer(DiscoveryRef ref) async =>
      switch (await _detail(ref, withViewer: false)) {
        Err(:final error) => Err(error),
        Ok(:final value) => Ok(
          TitleCastAndTrailer(
            cast: [
              for (final member in value.extras.cast)
                CastCredit(
                  name: member.person.name,
                  character: member.character,
                  photo: member.person.photo,
                  route: ModuleRoute(
                    instanceId: _instanceId,
                    path: personPath(member.person.id),
                  ),
                ),
            ],
            trailer: value.facts.videos
                .where((video) => video.kind == VideoKind.trailer)
                .firstOrNull
                ?.url,
            watch: value.facts.watch,
          ),
        ),
      };

  ServiceResult<TitleDetail> detailWithStanding(DiscoveryRef ref) =>
      _detail(ref, withViewer: true);

  ServiceResult<TitleRequests> requestsOf(DiscoveryRef ref) async {
    final (answer, viewer) = await (
      readRecord(
        _api,
        '${wireName(ref.mediaType)}/${ref.tmdbId}',
        (object) => object,
        timeout: RequestLookup.readTimeout,
      ),
      _viewer(timeout: RequestLookup.readTimeout),
    ).wait;
    switch (answer) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        return reading(() {
          final media = switch (value['mediaInfo']) {
            null => null,
            final info => asObject(info),
          };
          final standing = titleStanding(
            value,
            ref.mediaType,
            server: _server,
            viewer: viewer,
          );
          return TitleRequests(
            ref: ref,
            availability: _server.availability(media?['status']),
            availability4k: _server.availability(media?['status4k']),
            entries: [
              for (final request in standing.requests)
                TitleRequestEntry(
                  status: request.status,
                  is4k: request.is4k,
                  requester: request.requestedBy.name,
                ),
            ],
          );
        });
    }
  }

  ServiceResult<TitleDetail> _detail(
    DiscoveryRef ref, {
    required bool withViewer,
  }) async {
    final (answer, viewer) = await (
      readRecord(
        _api,
        '${wireName(ref.mediaType)}/${ref.tmdbId}',
        (object) => object,
      ),
      withViewer ? _viewer() : Future<Viewer?>.value(),
    ).wait;
    switch (answer) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final cacheImages = await _cacheImages(
          [value],
          backdrop: true,
          people: true,
        );
        return reading(
          () => TitleDetail(
            title: discoveryTitle(
              value,
              ref.mediaType,
              server: _server,
              cacheImages: cacheImages,
            ),
            extras: titleExtras(
              value,
              ref.mediaType,
              server: _server,
              cacheImages: cacheImages,
            ),
            facts: titleFactsOf(
              value,
              ref.mediaType,
              server: _server,
              cacheImages: cacheImages,
            ),
            standing: withViewer
                ? titleStanding(
                    value,
                    ref.mediaType,
                    server: _server,
                    viewer: viewer,
                  )
                : const TitleStanding(),
          ),
        );
    }
  }

  Future<Viewer?> _viewer({Duration? timeout}) async =>
      switch (await readRecord(
        _api,
        'auth/me',
        (object) => (
          id: requireInt(object, 'id'),
          bits: requireInt(object, 'permissions'),
        ),
        timeout: timeout,
      )) {
        Ok(:final value) => value,
        Err() => null,
      };

  Future<bool?> _cacheImages(
    List<JsonObject> titles, {
    bool backdrop = false,
    bool people = false,
  }) async {
    if (titles.every(
      (title) =>
          title['posterPath'] == null &&
          title['profilePath'] is! String &&
          (!backdrop || title['backdropPath'] == null) &&
          (!people || !anyPhotoPath(title)),
    )) {
      return null;
    }
    return switch (await _api.readObject('settings/public')) {
      Ok(:final value) => value['cacheImages'] == true,
      Err() => null,
    };
  }

  @override
  ModuleRoute entryRoute() =>
      ModuleRoute(instanceId: _instanceId, path: discoverPattern);

  @override
  ModuleRoute categoryRoute(DiscoveryCategory category) =>
      browseCategoryRoute(_instanceId, category);

  @override
  ModuleRoute facetRoute(DiscoveryMediaType mediaType, DiscoveryFacet facet) =>
      facetStartRoute(_instanceId, mediaType, facet);

  @override
  ModuleRoute detailRoute(DiscoveryTitle title) => ModuleRoute(
    instanceId: _instanceId,
    path: titlePath(titlePattern, title),
  );
}
