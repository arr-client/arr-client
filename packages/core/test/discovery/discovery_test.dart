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
}) => DiscoveryTitle(
  tmdbId: id,
  mediaType: type,
  title: 'Title $id',
  tvdbId: tvdb,
  availability: Availability.unknown,
  availability4k: Availability.unknown,
);

ResultPage<DiscoveryTitle> _page(List<DiscoveryTitle> titles) =>
    ResultPage(items: titles, page: 1, hasMore: false);

class _Provider implements DiscoveryProvider {
  final pages =
      <DiscoveryCategory, Result<ResultPage<DiscoveryTitle>, ServiceFailure>>{};
  final recommendations =
      <int, Result<ResultPage<DiscoveryTitle>, ServiceFailure>>{};
  final asked = <String>[];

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

void main() {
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

  group('seeds', () {
    test('keep the newest with a TMDB id, up to the limit', () {
      final picked = pickSeeds([
        const DiscoverySeed(title: 'No id'),
        for (var id = 1; id <= 8; id++)
          DiscoverySeed(title: 'Seed $id', tmdbId: id),
      ]);

      expect([for (final seed in picked) seed.tmdbId], [1, 2, 3, 4, 5]);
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

    test('opens a title on its own provider', () {
      final route = source.detailRoute(_show(7));

      expect(route?.location, '/instances/seerr-1/seerr/titles/series/7');
    });
  });
}
