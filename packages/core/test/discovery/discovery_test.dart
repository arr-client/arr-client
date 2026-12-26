import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

DiscoveryEntry _show(int id, {int? tvdb, String? name}) => DiscoveryEntry(
  tmdbId: id,
  mediaType: DiscoveryMediaType.series,
  title: name ?? 'Show $id',
  tvdbId: tvdb,
);

DiscoveryTitle _title(
  int id, {
  DiscoveryMediaType type = DiscoveryMediaType.series,
  int? tvdb,
  String? name,
  int? year,
  Availability availability = Availability.unknown,
  RequestStatus? requestStatus,
  double? rating,
}) => DiscoveryTitle(
  tmdbId: id,
  mediaType: type,
  title: name ?? 'Title $id',
  tvdbId: tvdb,
  year: year,
  availability: availability,
  availability4k: Availability.unknown,
  requestStatus: requestStatus,
  rating: rating,
);

ResultPage<DiscoveryTitle> _page(List<DiscoveryTitle> titles) =>
    ResultPage(items: titles, page: 1, hasMore: false);

class _Provider implements DiscoveryProvider {
  final pages =
      <DiscoveryCategory, Result<ResultPage<DiscoveryTitle>, ServiceFailure>>{};
  final recommendations =
      <int, Result<ResultPage<DiscoveryTitle>, ServiceFailure>>{};
  final asked = <String>[];
  final searches =
      <String, Result<ResultPage<DiscoveryTitle>, ServiceFailure>>{};
  Result<List<DiscoveryFacet>, ServiceFailure> genreAnswer = const Ok([]);
  final browsed =
      <String, Result<ResultPage<DiscoveryTitle>, ServiceFailure>>{};

  @override
  ServiceResult<List<DiscoveryFacet>> genres(
    DiscoveryMediaType mediaType,
  ) async {
    asked.add('genres ${mediaType.name}');
    return genreAnswer;
  }

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> browse(
    DiscoveryMediaType mediaType,
    DiscoveryFacet facet, {
    int page = 1,
  }) async {
    asked.add('browse ${mediaType.name} ${facet.kind.name} ${facet.id}');
    return browsed['${facet.kind.name} ${facet.id}'] ?? const Err(NotFound());
  }

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> search(
    String term, {
    int page = 1,
  }) async {
    asked.add('search $term');
    return searches[term] ?? const Err(NotFound());
  }

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> discover(
    DiscoveryCategory category, {
    int page = 1,
  }) async {
    asked.add(category.name);
    return pages[category] ?? const Err(NotFound());
  }

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> related(
    DiscoveryRef ref, {
    int page = 1,
  }) async {
    asked.add('related ${ref.tmdbId}');
    return recommendations[ref.tmdbId] ?? const Err(NotFound());
  }

  @override
  ModuleRoute entryRoute() =>
      const ModuleRoute(instanceId: 'seerr-1', path: 'seerr/discover');

  @override
  ModuleRoute detailRoute(DiscoveryTitle title) => ModuleRoute(
    instanceId: 'seerr-1',
    path: 'seerr/titles/${title.mediaType.name}/${title.tmdbId}',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Lookup implements LookupProvider {
  final answers = <String, List<AddCandidate>>{};
  final terms = <String>[];

  @override
  ServiceResult<List<AddCandidate>> lookup(String term) async {
    terms.add(term);
    return Ok(answers[term] ?? const []);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AddCandidate _candidate(String name, {int? tmdb, int? tvdb, int? year}) =>
    AddCandidate(
      kind: MediaKind.series,
      title: name,
      year: year,
      externalIds: ExternalIds(tmdbId: tmdb, tvdbId: tvdb),
    );

void main() {
  group('finding a show to add', () {
    late _Lookup lookup;
    final entry = _show(50, name: 'The Show').because(const []);

    setUp(() => lookup = _Lookup());

    test('takes a result by its TMDB id', () async {
      lookup.answers['tmdb:50'] = [_candidate('Other name', tmdb: 50, tvdb: 5)];

      final found = await findForAdd(lookup, entry);

      expect((found as AddFound).candidate.externalIds.tvdbId, 5);
      expect(lookup.terms, ['tmdb:50']);
    });

    test('does not take a lone result whose title does not match', () async {
      lookup.answers['tmdb:50'] = [_candidate('Something Else', tvdb: 5)];

      final found = await findForAdd(lookup, entry);

      expect(found, isA<AddMissing>());
      expect(lookup.terms, ['tmdb:50', 'The Show']);
    });

    test(
      'drops a result with another TMDB id even when the year is equal',
      () async {
        lookup.answers['tmdb:50'] = [
          _candidate('Show', tmdb: 99, tvdb: 5, year: 2024),
        ];
        final dated = DiscoveryEntry(
          tmdbId: 50,
          mediaType: DiscoveryMediaType.series,
          title: 'The Show',
          year: 2024,
        );

        final found = await findForAdd(lookup, dated);

        expect(found, isA<AddMissing>());
        expect(lookup.terms, ['tmdb:50', 'The Show']);
      },
    );

    test('drops a result with another TMDB id when no year is known', () async {
      lookup.answers['The Show'] = [_candidate('Show', tmdb: 99)];

      final found = await findForAdd(lookup, entry);

      expect(found, isA<AddMissing>());
    });

    test(
      'drops a result with another TVDB id, then takes the next term',
      () async {
        lookup.answers['tvdb:5'] = [_candidate('Show', tvdb: 6)];
        lookup.answers['tmdb:50'] = [_candidate('Show', tvdb: 5)];
        final known = DiscoveryEntry(
          tmdbId: 50,
          mediaType: DiscoveryMediaType.series,
          title: 'The Show',
          tvdbId: 5,
        );

        final found = await findForAdd(lookup, known);

        expect((found as AddFound).candidate.externalIds.tvdbId, 5);
        expect(lookup.terms, ['tvdb:5', 'tmdb:50']);
      },
    );

    test('a later id match beats earlier title matches', () async {
      lookup.answers['tmdb:50'] = [
        _candidate('Show', tvdb: 1),
        _candidate('Show', tvdb: 2),
      ];
      lookup.answers['The Show'] = [_candidate('Other', tmdb: 50, tvdb: 3)];

      final found = await findForAdd(lookup, entry);

      expect((found as AddFound).candidate.externalIds.tvdbId, 3);
    });

    test('the same show on two terms is one match, not an ambiguity', () async {
      lookup.answers['tmdb:50'] = [_candidate('Show', tvdb: 1)];
      lookup.answers['The Show'] = [_candidate('Show', tvdb: 1)];

      final found = await findForAdd(lookup, entry);

      expect((found as AddFound).candidate.externalIds.tvdbId, 1);
    });

    test('drops the only title match when its TVDB id differs', () async {
      lookup.answers['The Show'] = [_candidate('Show', tvdb: 6)];
      final known = DiscoveryEntry(
        tmdbId: 50,
        mediaType: DiscoveryMediaType.series,
        title: 'The Show',
        tvdbId: 5,
      );

      final found = await findForAdd(lookup, known);

      expect(found, isA<AddMissing>());
    });

    test('takes a lone result whose title and year match', () async {
      lookup.answers['tmdb:50'] = [_candidate('Show', tvdb: 5)];

      final found = await findForAdd(lookup, entry);

      expect((found as AddFound).candidate.externalIds.tvdbId, 5);
    });

    test(
      'does not take a lone result that is another show by its id',
      () async {
        lookup.answers['tmdb:50'] = [
          _candidate('Show', tmdb: 99, tvdb: 5, year: 1990),
        ];
        final dated = DiscoveryEntry(
          tmdbId: 50,
          mediaType: DiscoveryMediaType.series,
          title: 'The Show',
          year: 2024,
        );

        final found = await findForAdd(lookup, dated);

        expect(found, isA<AddMissing>());
      },
    );

    test('falls back to a search by title and year', () async {
      lookup.answers['The Show'] = [
        _candidate('Show', tvdb: 1, year: 1990),
        _candidate('Show', tvdb: 2, year: 2024),
      ];
      final dated = DiscoveryEntry(
        tmdbId: 50,
        mediaType: DiscoveryMediaType.series,
        title: 'The Show',
        year: 2024,
      );

      final found = await findForAdd(lookup, dated);

      expect((found as AddFound).candidate.externalIds.tvdbId, 2);
      expect(lookup.terms, ['tmdb:50', 'The Show']);
    });

    test(
      'never picks between several results of the same title and year',
      () async {
        lookup.answers['The Show'] = [
          _candidate('Show', tvdb: 1, year: 2024),
          _candidate('The Show', tvdb: 2, year: 2024),
        ];
        final dated = DiscoveryEntry(
          tmdbId: 50,
          mediaType: DiscoveryMediaType.series,
          title: 'The Show',
          year: 2024,
        );

        final found = await findForAdd(lookup, dated);

        expect((found as AddAmbiguous).term, 'The Show');
      },
    );

    test('an id match wins over several title matches', () async {
      lookup.answers['The Show'] = [
        _candidate('Show', tvdb: 1, year: 2024),
        _candidate('Show', tvdb: 2, tmdb: 50, year: 2024),
      ];

      final found = await findForAdd(lookup, entry);

      expect((found as AddFound).candidate.externalIds.tvdbId, 2);
    });

    test('asks by TVDB id first when it is known', () async {
      lookup.answers['tvdb:5'] = [_candidate('Show', tvdb: 5)];
      final known = DiscoveryEntry(
        tmdbId: 50,
        mediaType: DiscoveryMediaType.series,
        title: 'The Show',
        tvdbId: 5,
      );

      await findForAdd(lookup, known);

      expect(lookup.terms, ['tvdb:5']);
    });

    test('says plainly that nothing was found', () async {
      final found = await findForAdd(lookup, entry);

      expect((found as AddMissing).failure, isA<NotFound>());
    });
  });

  group('holdings', () {
    const holdings = DiscoveryHoldings(tmdbIds: {1}, tvdbIds: {20});

    test('match on the TMDB id or the TVDB id', () {
      expect(holdings.holds(_show(1)), isTrue);
      expect(holdings.holds(_show(2, tvdb: 20)), isTrue);
      expect(holdings.holds(_show(2, tvdb: 21)), isFalse);
      expect(holdings.holds(_show(2)), isFalse);
    });

    test('are left out of a shelf, once each, up to the limit', () {
      final shown = notHeld([
        _show(1),
        _show(2),
        _show(2),
        _show(3, tvdb: 20),
        _show(4),
      ], holdings);
      expect([for (final entry in shown) entry.tmdbId], [2, 4]);

      final many = notHeld([
        for (var id = 100; id < 140; id++) _show(id),
      ], const DiscoveryHoldings());
      expect(many, hasLength(discoveryShelfLimit));
    });
  });

  group('titles', () {
    test('are normalised for case, punctuation, spaces and a leading The', () {
      expect(normalizedTitle('The Office (US)'), normalizedTitle('office us'));
      expect(normalizedTitle("Marvel's  Daredevil"), 'marvelsdaredevil');
      expect(normalizedTitle('...'), '');
      expect(normalizedTitle('Tom & Jerry'), normalizedTitle('Tom and Jerry'));
      expect(normalizedTitle('Fargo (2014)'), normalizedTitle('Fargo'));
      expect(normalizedTitle('1923'), '1923');
    });

    test('match on year only when both are known', () {
      expect(sameTitleAndYear('Fargo', 2014, 'FARGO', 2014), isTrue);
      expect(sameTitleAndYear('Fargo', 2014, 'Fargo', 1996), isFalse);
      expect(sameTitleAndYear('Fargo', null, 'Fargo', 1996), isTrue);
      expect(sameTitleAndYear('', 2000, '', 2000), isFalse);
    });

    test('hold a show that carries no id', () {
      final holdings = DiscoveryHoldings(
        titles: {
          normalizedTitle('The Expanse'): {2015},
          normalizedTitle('Fargo'): {null},
        },
      );
      DiscoveryEntry named(String name, int? year) => DiscoveryEntry(
        tmdbId: 1,
        mediaType: DiscoveryMediaType.series,
        title: name,
        year: year,
      );

      expect(holdings.holds(named('Expanse', 2015)), isTrue);
      expect(holdings.holds(named('Expanse', 2020)), isFalse);
      expect(holdings.holds(named('Expanse', null)), isTrue);
      expect(holdings.holds(named('Fargo', 1996)), isTrue);
      expect(holdings.holds(named('Other', 2015)), isFalse);
    });
  });

  group('seeds', () {
    test('keep the newest with a title, up to the limit', () {
      final picked = pickSeeds([
        const DiscoverySeed(title: ' '),
        for (var id = 1; id <= 8; id++)
          DiscoverySeed(title: 'Seed $id', tmdbId: id),
      ]);

      expect([for (final seed in picked) seed.tmdbId], [1, 2, 3, 4, 5]);
    });

    test('keep a show that has no TMDB id', () {
      final picked = pickSeeds([const DiscoverySeed(title: 'Old Sonarr')]);

      expect(picked.single.tmdbId, isNull);
    });
  });

  group('recommendations', () {
    test('rank by how many of your shows point to them', () {
      const a = DiscoverySeed(title: 'A', tmdbId: 1);
      const b = DiscoverySeed(title: 'B', tmdbId: 2);
      const c = DiscoverySeed(title: 'C', tmdbId: 3);

      final ranked = rankByRecommenders([
        (a, [_show(10), _show(11), _show(12)]),
        (b, [_show(12), _show(13), _show(11)]),
        (c, [_show(12), _show(1), _show(10)]),
      ]);

      expect([for (final entry in ranked) entry.tmdbId], [12, 10, 11, 13, 1]);
      expect(ranked.first.becauseOf, ['A', 'B', 'C']);
      expect(ranked[1].becauseOf, ['A', 'C']);
      expect(ranked[3].becauseOf, ['B']);
      expect(ranked.last.becauseOf, ['C']);
    });

    test('never recommend the show they come from', () {
      const a = DiscoverySeed(title: 'A', tmdbId: 1);

      final ranked = rankByRecommenders([
        (a, [_show(1), _show(2)]),
      ]);

      expect([for (final entry in ranked) entry.tmdbId], [2]);
    });
  });

  test('merged lists alternate and drop repeats', () {
    final merged = mergeShelves([
      [_show(1), _show(2), _show(3)],
      [_show(2), _show(4)],
    ]);

    expect([for (final entry in merged) entry.tmdbId], [1, 2, 4, 3]);
  });

  group('the source over a provider', () {
    late _Provider provider;
    late ProviderDiscoverySource source;

    setUp(() {
      provider = _Provider();
      source = ProviderDiscoverySource(provider);
    });

    test('offers two shelves, and a third with shows to start from', () {
      expect(
        [for (final shelf in source.shelves(const [])) shelf.kind],
        [DiscoveryShelfKind.missedIt, DiscoveryShelfKind.upcoming],
      );
      final withLibrary = source.shelves(const [
        DiscoverySeed(title: 'A', tmdbId: 1),
      ]);
      expect(withLibrary.last.kind, DiscoveryShelfKind.becauseYouHave);
      expect(withLibrary.last.seeds, hasLength(1));
      expect(source.instanceId, 'seerr-1');
    });

    test('lists the genres and the networks of series', () async {
      provider.genreAnswer = const Ok([
        DiscoveryFacet(kind: DiscoveryFacetKind.genre, id: 18, name: 'Drama'),
      ]);

      final answer = await source.facets();

      final facets = (answer as Ok<List<DiscoveryFacet>, ServiceFailure>).value;
      expect(facets.first.name, 'Drama');
      expect(facets.skip(1), knownNetworks);
      expect(provider.asked, ['genres series']);
    });

    test('lists the genres and the studios of films', () async {
      provider.genreAnswer = const Ok([
        DiscoveryFacet(kind: DiscoveryFacetKind.genre, id: 28, name: 'Action'),
      ]);

      final answer = await ProviderDiscoverySource(
        provider,
        mediaType: DiscoveryMediaType.movie,
      ).facets();

      final facets = (answer as Ok<List<DiscoveryFacet>, ServiceFailure>).value;
      expect(facets.skip(1), knownStudios);
      expect(provider.asked, ['genres movie']);
    });

    test('fails to list facets when the genres cannot be read', () async {
      provider.genreAnswer = const Err(Unreachable());

      final answer = await source.facets();

      expect(answer, isA<Err<List<DiscoveryFacet>, ServiceFailure>>());
    });

    test('a facet shelf browses that facet, series only, not held', () async {
      const facet = DiscoveryFacet(
        kind: DiscoveryFacetKind.network,
        id: 213,
        name: 'Netflix',
      );
      provider.browsed['network 213'] = Ok(
        _page([
          _title(1),
          _title(2, type: DiscoveryMediaType.movie),
          _title(3, availability: Availability.available),
        ]),
      );

      final answer = await source.load(
        const DiscoveryShelfSpec(
          id: 'facet-network-213',
          kind: DiscoveryShelfKind.facet,
          facet: facet,
        ),
      );

      expect(
        [
          for (final entry
              in (answer as Ok<List<DiscoveryEntry>, ServiceFailure>).value)
            entry.tmdbId,
        ],
        [1],
      );
      expect(provider.asked, ['browse series network 213']);
    });

    test('a facet shelf without a facet is empty and asks nothing', () async {
      final answer = await source.load(
        const DiscoveryShelfSpec(id: 'f', kind: DiscoveryShelfKind.facet),
      );

      expect(
        (answer as Ok<List<DiscoveryEntry>, ServiceFailure>).value,
        isEmpty,
      );
      expect(provider.asked, isEmpty);
    });

    test('a facet shelf passes the failure on', () async {
      final answer = await source.load(
        const DiscoveryShelfSpec(
          id: 'f',
          kind: DiscoveryShelfKind.facet,
          facet: DiscoveryFacet(
            kind: DiscoveryFacetKind.genre,
            id: 1,
            name: 'A',
          ),
        ),
      );

      expect(answer, isA<Err<List<DiscoveryEntry>, ServiceFailure>>());
    });

    test('shelf specs differ by their facet', () {
      const a = DiscoveryFacet(
        kind: DiscoveryFacetKind.genre,
        id: 1,
        name: 'A',
      );
      const b = DiscoveryFacet(
        kind: DiscoveryFacetKind.genre,
        id: 2,
        name: 'B',
      );
      const one = DiscoveryShelfSpec(
        id: 'f',
        kind: DiscoveryShelfKind.facet,
        facet: a,
      );

      expect(
        one,
        const DiscoveryShelfSpec(
          id: 'f',
          kind: DiscoveryShelfKind.facet,
          facet: a,
        ),
      );
      expect(
        one,
        isNot(
          const DiscoveryShelfSpec(
            id: 'f',
            kind: DiscoveryShelfKind.facet,
            facet: b,
          ),
        ),
      );
      expect(
        one.hashCode,
        isNot(
          const DiscoveryShelfSpec(
            id: 'f',
            kind: DiscoveryShelfKind.facet,
            facet: b,
          ).hashCode,
        ),
      );
    });

    test('missed it merges trending and popular series, no films', () async {
      provider.pages[DiscoveryCategory.trending] = Ok(
        _page([_title(1), _title(2, type: DiscoveryMediaType.movie)]),
      );
      provider.pages[DiscoveryCategory.popularSeries] = Ok(
        _page([_title(1), _title(3, tvdb: 30)]),
      );

      final answer = await source.load(
        const DiscoveryShelfSpec(
          id: 'missed',
          kind: DiscoveryShelfKind.missedIt,
        ),
      );

      final entries =
          (answer as Ok<List<DiscoveryEntry>, ServiceFailure>).value;
      expect([for (final entry in entries) entry.tmdbId], [1, 3]);
      expect(entries.last.tvdbId, 30);
      expect(provider.asked, ['trending', 'popularSeries']);
    });

    test('missed it keeps one half when the other fails', () async {
      provider.pages[DiscoveryCategory.popularSeries] = Ok(_page([_title(3)]));

      final answer = await source.load(
        const DiscoveryShelfSpec(
          id: 'missed',
          kind: DiscoveryShelfKind.missedIt,
        ),
      );

      expect(
        (answer as Ok<List<DiscoveryEntry>, ServiceFailure>).value,
        hasLength(1),
      );
    });

    test('missed it fails when both halves fail', () async {
      final answer = await source.load(
        const DiscoveryShelfSpec(
          id: 'missed',
          kind: DiscoveryShelfKind.missedIt,
        ),
      );

      expect(answer, isA<Err<List<DiscoveryEntry>, ServiceFailure>>());
    });

    test('upcoming reads upcoming series only', () async {
      provider.pages[DiscoveryCategory.upcomingSeries] = Ok(
        _page([_title(5), _title(6, type: DiscoveryMediaType.movie)]),
      );

      final answer = await source.load(
        const DiscoveryShelfSpec(
          id: 'upcoming',
          kind: DiscoveryShelfKind.upcoming,
        ),
      );

      expect(
        [
          for (final entry
              in (answer as Ok<List<DiscoveryEntry>, ServiceFailure>).value)
            entry.tmdbId,
        ],
        [5],
      );
      expect(provider.asked, ['upcomingSeries']);
    });

    test(
      'a rating the title carries stays on the entry, and none stays none',
      () async {
        provider.pages[DiscoveryCategory.upcomingSeries] = Ok(
          _page([_title(5, rating: 7.5), _title(6)]),
        );
        provider.recommendations[1] = Ok(
          _page([_title(10, rating: 8.1), _title(11)]),
        );

        final upcoming = await source.load(
          const DiscoveryShelfSpec(
            id: 'upcoming',
            kind: DiscoveryShelfKind.upcoming,
          ),
        );
        final because = await source.load(
          const DiscoveryShelfSpec(
            id: 'because-you-have',
            kind: DiscoveryShelfKind.becauseYouHave,
            seeds: [DiscoverySeed(title: 'A', tmdbId: 1)],
          ),
        );

        List<double?> ratings(Result<List<DiscoveryEntry>, ServiceFailure> a) =>
            [
              for (final entry
                  in (a as Ok<List<DiscoveryEntry>, ServiceFailure>).value)
                entry.rating,
            ];
        expect(ratings(upcoming), [7.5, null]);
        expect(ratings(because), [8.1, null]);
      },
    );

    test('because you have asks once per seed and ranks', () async {
      provider.recommendations[1] = Ok(_page([_title(10), _title(11)]));
      provider.recommendations[2] = Ok(_page([_title(11)]));
      provider.recommendations[3] = const Err(ServerError(statusCode: 500));

      final answer = await source.load(
        const DiscoveryShelfSpec(
          id: 'because-you-have',
          kind: DiscoveryShelfKind.becauseYouHave,
          seeds: [
            DiscoverySeed(title: 'A', tmdbId: 1),
            DiscoverySeed(title: 'B', tmdbId: 2),
            DiscoverySeed(title: 'C', tmdbId: 3),
          ],
        ),
      );

      final entries =
          (answer as Ok<List<DiscoveryEntry>, ServiceFailure>).value;
      expect([for (final entry in entries) entry.tmdbId], [11, 10]);
      expect(entries.first.becauseOf, ['A', 'B']);
      expect(provider.asked, ['related 1', 'related 2', 'related 3']);
    });

    test('because you have fails when every seed fails', () async {
      final answer = await source.load(
        const DiscoveryShelfSpec(
          id: 'because-you-have',
          kind: DiscoveryShelfKind.becauseYouHave,
          seeds: [DiscoverySeed(title: 'A', tmdbId: 1)],
        ),
      );

      expect(answer, isA<Err<List<DiscoveryEntry>, ServiceFailure>>());
    });

    test(
      'hides what Seerr has as available and marks what is requested',
      () async {
        provider.pages[DiscoveryCategory.upcomingSeries] = Ok(
          _page([
            _title(1, availability: Availability.available),
            _title(2, availability: Availability.pending),
            _title(3, requestStatus: RequestStatus.approved),
            _title(4, requestStatus: RequestStatus.declined),
            _title(5),
          ]),
        );

        final answer = await source.load(
          const DiscoveryShelfSpec(
            id: 'upcoming',
            kind: DiscoveryShelfKind.upcoming,
          ),
        );

        final entries =
            (answer as Ok<List<DiscoveryEntry>, ServiceFailure>).value;
        expect([for (final e in entries) e.tmdbId], [2, 3, 4, 5]);
        expect(
          [for (final e in entries) e.requested],
          [true, true, false, false],
        );
      },
    );

    test(
      'because you have finds the TMDB id of a show Sonarr gave none',
      () async {
        provider.searches['Old Show'] = Ok(
          _page([
            _title(
              7,
              name: 'Old Show',
              year: 2001,
              type: DiscoveryMediaType.movie,
            ),
            _title(8, name: 'Old Show', year: 1999),
            _title(9, name: 'The Old Show', year: 2001),
          ]),
        );
        provider.recommendations[9] = Ok(_page([_title(20)]));

        final answer = await source.load(
          const DiscoveryShelfSpec(
            id: 'because-you-have',
            kind: DiscoveryShelfKind.becauseYouHave,
            seeds: [
              DiscoverySeed(title: 'Old Show', year: 2001),
              DiscoverySeed(title: 'Nobody Knows'),
            ],
          ),
        );

        final entries =
            (answer as Ok<List<DiscoveryEntry>, ServiceFailure>).value;
        expect([for (final e in entries) e.tmdbId], [20]);
        expect(entries.single.becauseOf, ['Old Show']);
        expect(provider.asked, contains('related 9'));
        expect(provider.asked, isNot(contains('related 7')));
      },
    );

    test(
      'a seed with several title matches and no id match gets no seed',
      () async {
        provider.searches['Old Show'] = Ok(
          _page([
            _title(8, name: 'Old Show', year: 2001),
            _title(9, name: 'Old Show', year: 2001),
          ]),
        );
        provider.recommendations[8] = Ok(_page([_title(20)]));
        provider.recommendations[9] = Ok(_page([_title(21)]));

        final answer = await source.load(
          const DiscoveryShelfSpec(
            id: 'because-you-have',
            kind: DiscoveryShelfKind.becauseYouHave,
            seeds: [DiscoverySeed(title: 'Old Show', year: 2001)],
          ),
        );

        expect(
          (answer as Ok<List<DiscoveryEntry>, ServiceFailure>).value,
          isEmpty,
        );
        expect(provider.asked, ['search Old Show']);
      },
    );

    test(
      'a seed takes the title match with its TVDB id, and drops another',
      () async {
        provider.searches['Old Show'] = Ok(
          _page([
            _title(8, name: 'Old Show', year: 2001, tvdb: 70),
            _title(9, name: 'Old Show', year: 2001, tvdb: 71),
          ]),
        );
        provider.recommendations[9] = Ok(_page([_title(21)]));

        final answer = await source.load(
          const DiscoveryShelfSpec(
            id: 'because-you-have',
            kind: DiscoveryShelfKind.becauseYouHave,
            seeds: [DiscoverySeed(title: 'Old Show', year: 2001, tvdbId: 71)],
          ),
        );

        expect(
          [
            for (final e
                in (answer as Ok<List<DiscoveryEntry>, ServiceFailure>).value)
              e.tmdbId,
          ],
          [21],
        );
        expect(provider.asked, ['search Old Show', 'related 9']);
      },
    );

    test('opens a title on its own provider', () {
      final route = source.detailRoute(_show(7));

      expect(route?.location, '/instances/seerr-1/seerr/titles/series/7');
    });

    test('has no request screen without a request capability', () {
      expect(source.requestRoute(_show(7)), isNull);
    });

    test('opens the request screen of the same service for a show', () {
      final asking = ProviderDiscoverySource(
        provider,
        requests: _Requests('seerr-1'),
      );

      final route = asking.requestRoute(_show(7));

      expect(
        route?.location,
        '/instances/seerr-1/seerr/titles/series/7/request?is4k=false',
      );
    });

    test('does not offer a request for a show already asked for', () {
      final asking = ProviderDiscoverySource(
        provider,
        requests: _Requests('seerr-1'),
      );

      expect(
        asking.requestRoute(
          const DiscoveryEntry(
            tmdbId: 7,
            mediaType: DiscoveryMediaType.series,
            title: 'Show 7',
            requested: true,
          ),
        ),
        isNull,
      );
    });
  });

  group('the source over a provider for movies', () {
    late _Provider provider;
    late ProviderDiscoverySource source;

    setUp(() {
      provider = _Provider();
      source = ProviderDiscoverySource(
        provider,
        requests: _Requests('seerr-1'),
        mediaType: DiscoveryMediaType.movie,
      );
    });

    const movie = DiscoveryMediaType.movie;

    test('missed it merges trending and popular movies, no series', () async {
      provider.pages[DiscoveryCategory.trending] = Ok(
        _page([_title(1, type: movie), _title(2)]),
      );
      provider.pages[DiscoveryCategory.popularMovies] = Ok(
        _page([_title(1, type: movie), _title(3, type: movie)]),
      );

      final answer = await source.load(
        const DiscoveryShelfSpec(
          id: 'missed',
          kind: DiscoveryShelfKind.missedIt,
        ),
      );

      final entries =
          (answer as Ok<List<DiscoveryEntry>, ServiceFailure>).value;
      expect([for (final entry in entries) entry.tmdbId], [1, 3]);
      expect(entries.every((entry) => entry.mediaType == movie), isTrue);
      expect(provider.asked, ['trending', 'popularMovies']);
    });

    test('upcoming reads upcoming movies only', () async {
      provider.pages[DiscoveryCategory.upcomingMovies] = Ok(
        _page([_title(5, type: movie), _title(6)]),
      );

      final answer = await source.load(
        const DiscoveryShelfSpec(
          id: 'upcoming',
          kind: DiscoveryShelfKind.upcoming,
        ),
      );

      expect(
        [
          for (final entry
              in (answer as Ok<List<DiscoveryEntry>, ServiceFailure>).value)
            entry.tmdbId,
        ],
        [5],
      );
      expect(provider.asked, ['upcomingMovies']);
    });

    test('hides available movies and marks requested ones', () async {
      provider.pages[DiscoveryCategory.upcomingMovies] = Ok(
        _page([
          _title(1, type: movie, availability: Availability.available),
          _title(2, type: movie, requestStatus: RequestStatus.pending),
          _title(3, type: movie),
        ]),
      );

      final answer = await source.load(
        const DiscoveryShelfSpec(
          id: 'upcoming',
          kind: DiscoveryShelfKind.upcoming,
        ),
      );

      final entries =
          (answer as Ok<List<DiscoveryEntry>, ServiceFailure>).value;
      expect([for (final entry in entries) entry.tmdbId], [2, 3]);
      expect([for (final entry in entries) entry.requested], [true, false]);
    });

    test('because you have asks for movie recommendations', () async {
      final asked = <DiscoveryRef>[];
      final recording = _Recording(provider, asked);
      final recommending = ProviderDiscoverySource(recording, mediaType: movie);
      provider.recommendations[1] = Ok(
        _page([_title(10, type: movie), _title(11)]),
      );

      final answer = await recommending.load(
        const DiscoveryShelfSpec(
          id: 'because-you-have',
          kind: DiscoveryShelfKind.becauseYouHave,
          seeds: [DiscoverySeed(title: 'A', tmdbId: 1)],
        ),
      );

      expect(asked.single, const DiscoveryRef(mediaType: movie, tmdbId: 1));
      expect(
        [
          for (final entry
              in (answer as Ok<List<DiscoveryEntry>, ServiceFailure>).value)
            entry.tmdbId,
        ],
        [10],
      );
    });

    test('finds the TMDB id of a library movie by title and year', () async {
      provider.searches['Heat'] = Ok(
        _page([
          _title(60, name: 'Heat', year: 1995),
          _title(61, type: movie, name: 'Heat', year: 1995),
        ]),
      );
      provider.recommendations[61] = Ok(_page([_title(62, type: movie)]));

      final answer = await source.load(
        const DiscoveryShelfSpec(
          id: 'because-you-have',
          kind: DiscoveryShelfKind.becauseYouHave,
          seeds: [DiscoverySeed(title: 'Heat', year: 1995)],
        ),
      );

      expect(provider.asked, ['search Heat', 'related 61']);
      expect(
        (answer as Ok<List<DiscoveryEntry>, ServiceFailure>).value,
        hasLength(1),
      );
    });

    test('opens the request screen of the same service for a movie', () {
      final route = source.requestRoute(
        const DiscoveryEntry(tmdbId: 7, mediaType: movie, title: 'Movie 7'),
      );

      expect(
        route?.location,
        '/instances/seerr-1/seerr/titles/movie/7/request?is4k=false',
      );
    });
  });

  group('the library of movies', () {
    Movie held(
      int id,
      String name, {
      int? tmdb,
      int? year,
      bool monitored = true,
      DateTime? added,
    }) => Movie(
      ref: ItemRef(instanceId: 'radarr-1', kind: MediaKind.movie, remoteId: id),
      title: name,
      sortTitle: name.toLowerCase(),
      monitored: monitored,
      state: ItemState.downloaded,
      year: year,
      addedAt: added,
      ids: MovieIds(tmdb: tmdb),
    );

    test('holds by TMDB id and by title and year', () {
      final library = libraryOfMovies([
        held(1, 'Heat', tmdb: 949, year: 1995),
        held(2, 'No Ids', year: 2001),
      ]);

      DiscoveryEntry entry(int id, String name, int? year) => DiscoveryEntry(
        tmdbId: id,
        mediaType: DiscoveryMediaType.movie,
        title: name,
        year: year,
      );

      expect(library.holdings.holds(entry(949, 'Other', 2000)), isTrue);
      expect(library.holdings.holds(entry(1, 'No Ids', 2001)), isTrue);
      expect(library.holdings.holds(entry(1, 'No Ids', 1999)), isFalse);
      expect(library.holdings.holds(entry(2, 'Fresh', 2020)), isFalse);
    });

    test('seeds start with monitored, newest first, and skip series', () {
      final library = libraryOfMovies([
        held(1, 'Old', tmdb: 1, added: DateTime(2020)),
        held(
          2,
          'Unmonitored',
          tmdb: 2,
          monitored: false,
          added: DateTime(2026),
        ),
        held(3, 'New', tmdb: 3, added: DateTime(2025)),
        Series(
          ref: const ItemRef(
            instanceId: 's',
            kind: MediaKind.series,
            remoteId: 9,
          ),
          title: 'A Show',
          sortTitle: 'a show',
          monitored: true,
          state: ItemState.downloaded,
          ids: const SeriesIds(tmdb: 9),
        ),
      ]);

      expect(
        [for (final seed in library.seeds) seed.title],
        ['New', 'Old', 'Unmonitored'],
      );
      expect(library.holdings.tmdbIds, {1, 2, 3});
    });
  });
}

class _Recording implements DiscoveryProvider {
  _Recording(this._inner, this.refs);

  final _Provider _inner;
  final List<DiscoveryRef> refs;

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> related(
    DiscoveryRef ref, {
    int page = 1,
  }) {
    refs.add(ref);
    return _inner.related(ref, page: page);
  }

  @override
  ModuleRoute entryRoute() => _inner.entryRoute();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Requests implements RequestProvider {
  _Requests(this.instanceId);

  final String instanceId;

  @override
  ModuleRoute requestRoute(DiscoveryTitle title, {required bool is4k}) =>
      ModuleRoute(
        instanceId: instanceId,
        path: 'seerr/titles/${title.mediaType.name}/${title.tmdbId}/request',
        query: {'is4k': '$is4k'},
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
