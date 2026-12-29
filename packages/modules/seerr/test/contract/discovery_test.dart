import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _lists = {
  DiscoveryCategory.trending: ('discover/trending', 'discover_trending'),
  DiscoveryCategory.popularMovies: ('discover/movies', 'discover_movies'),
  DiscoveryCategory.popularSeries: ('discover/tv', 'discover_tv'),
  DiscoveryCategory.upcomingMovies: (
    'discover/movies/upcoming',
    'discover_movies_upcoming',
  ),
  DiscoveryCategory.upcomingSeries: (
    'discover/tv/upcoming',
    'discover_tv_upcoming',
  ),
};

const _film = DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: 10331);

List<Map<String, Object?>> _titles(
  String name, [
  Product product = Product.seerr,
]) => [
  for (final result in results(name, product))
    if (result['mediaType'] case 'movie' || 'tv') result,
];

int? _year(Object? date) =>
    date is String && date.length >= 4 ? int.parse(date.substring(0, 4)) : null;

void _expectMatches(DiscoveryTitle found, Map<String, Object?> wire) {
  final isMovie = wire['mediaType'] == 'movie';
  expect(found.tmdbId, wire['id']);
  expect(
    found.mediaType,
    isMovie ? DiscoveryMediaType.movie : DiscoveryMediaType.series,
  );
  expect(found.title, wire[isMovie ? 'title' : 'name']);
  expect(found.year, _year(wire[isMovie ? 'releaseDate' : 'firstAirDate']));
  final votes = wire['voteCount'];
  final average = wire['voteAverage'];
  expect(
    found.rating,
    votes is int && votes > 0 && average is num && average > 0 && average <= 10
        ? average.toDouble()
        : isNull,
  );
  final media = wire['mediaInfo'] as Map<String, Object?>?;
  expect(found.mediaId, media?['id']);
  if (media == null) {
    expect(found.availability, Availability.unknown);
    expect(found.availability4k, Availability.unknown);
  }
}

void main() {
  group('discover', () {
    for (final MapEntry(key: category, value: (path, name)) in _lists.entries) {
      test('lists ${category.name}', () async {
        final http = FakeSeerr()..set('GET api/v1/$path', ok(fixture(name)));

        final page = valueOf(await discovery(http).discover(category));

        expect(http.reads(path).single.query, {
          'page': ['1'],
        });
        final wire = _titles(name);
        expect(page.items, hasLength(wire.length));
        for (final (index, found) in page.items.indexed) {
          _expectMatches(found, wire[index]);
        }
        expect(page.page, 1);
        expect(
          page.hasMore,
          (recorded(name)['page']! as int) <
              (recorded(name)['totalPages']! as int),
        );
        expect(http.writes, isEmpty);
      });
    }

    test('reads a rating only where people voted', () async {
      final http = FakeSeerr()
        ..set('GET api/v1/discover/trending', ok(fixture('discover_trending')));

      final page = valueOf(
        await discovery(http).discover(DiscoveryCategory.trending),
      );

      final wire = _titles('discover_trending');
      final unvoted = [
        for (final (index, entry) in wire.indexed)
          if (entry['voteCount'] == 0) index,
      ];
      expect(unvoted, isNotEmpty);
      for (final index in unvoted) {
        expect(page.items[index].rating, isNull);
      }
      expect(page.items.where((title) => title.rating != null), isNotEmpty);
    });

    test('carries the backdrop of each trending title as fanart', () async {
      final http = FakeSeerr()
        ..set('GET api/v1/discover/trending', ok(fixture('discover_trending')));

      final page = valueOf(
        await discovery(http).discover(DiscoveryCategory.trending),
      );

      final wire = _titles('discover_trending');
      var seen = 0;
      for (final (index, found) in page.items.indexed) {
        final path = wire[index]['backdropPath'];
        if (path is! String) {
          expect(found.backdrop, isNull);
          continue;
        }
        seen++;
        final backdrop = found.backdrop!;
        expect(backdrop.type, MediaImageType.fanart);
        expect(
          backdrop.instancePath ?? backdrop.remoteUrl!.path,
          endsWith(path),
        );
        expect(
          backdrop.instancePath ?? backdrop.remoteUrl!.path,
          contains('w780'),
        );
      }
      expect(seen, greaterThan(0));
    });

    test('a trending title without a backdrop path has no backdrop', () async {
      final wire = recorded('discover_trending');
      final edited = {
        ...wire,
        'results': [
          for (final result in wire['results']! as List<Object?>)
            {...(result! as Map<String, Object?>), 'backdropPath': null},
        ],
      };
      final http = FakeSeerr()
        ..set('GET api/v1/discover/trending', json(edited));

      final page = valueOf(
        await discovery(http).discover(DiscoveryCategory.trending),
      );

      expect(page.items, isNotEmpty);
      expect(page.items.every((title) => title.backdrop == null), isTrue);
      expect(page.items.any((title) => title.poster != null), isTrue);
    });

    test(
      'a title with only a backdrop still reads the image setting',
      () async {
        final wire = recorded('discover_trending');
        final edited = {
          ...wire,
          'results': [
            for (final result in wire['results']! as List<Object?>)
              {...(result! as Map<String, Object?>), 'posterPath': null},
          ],
        };
        final http = FakeSeerr()
          ..set('GET api/v1/discover/trending', json(edited));

        final page = valueOf(
          await discovery(http).discover(DiscoveryCategory.trending),
        );

        expect(http.reads('settings/public'), hasLength(1));
        expect(page.items.every((title) => title.poster == null), isTrue);
        expect(page.items.any((title) => title.backdrop != null), isTrue);
      },
    );

    test('asks for a later page and knows the last', () async {
      final http = FakeSeerr()
        ..set(
          'GET api/v1/discover/movies',
          json({...recorded('discover_movies'), 'page': 3, 'totalPages': 3}),
        );

      final page = valueOf(
        await discovery(http)
            .discover(DiscoveryCategory.popularMovies, page: 3),
      );

      expect(http.reads('discover/movies').single.query, {
        'page': ['3'],
      });
      expect(page.page, 3);
      expect(page.hasMore, isFalse);
    });
  });

  group('genres and browsing', () {
    const genre = DiscoveryFacet(
      kind: DiscoveryFacetKind.genre,
      id: 18,
      name: 'Drama',
    );
    const network = DiscoveryFacet(
      kind: DiscoveryFacetKind.network,
      id: 213,
      name: 'Netflix',
    );
    const studio = DiscoveryFacet(
      kind: DiscoveryFacetKind.studio,
      id: 420,
      name: 'Marvel',
    );

    List<Object?> wireList(String name, Product product) =>
        jsonDecode(fixture(name, product)) as List<Object?>;

    for (final product in Product.values) {
      group(product.label, () {
        for (final type in DiscoveryMediaType.values) {
          final movies = type == DiscoveryMediaType.movie;
          final wire = movies ? 'movie' : 'tv';
          test('lists the genres of ${type.name}', () async {
            final http = FakeSeerr(product: product)
              ..set(
                'GET api/v1/genres/$wire',
                ok(fixture('genres_$wire', product)),
              );

            final found = valueOf(await discovery(http).genres(type));

            final recordedGenres = wireList('genres_$wire', product);
            expect(found, hasLength(recordedGenres.length));
            for (final (index, entry) in found.indexed) {
              final raw = recordedGenres[index]! as Map<String, Object?>;
              expect(entry.kind, DiscoveryFacetKind.genre);
              expect(entry.id, raw['id']);
              expect(entry.name, raw['name']);
            }
            expect(http.reads('genres/$wire'), hasLength(1));
            expect(http.writes, isEmpty);
          });

          final browsed = [
            (
              genre,
              movies ? 'discover/movies/genre/18' : 'discover/tv/genre/18',
              movies ? 'discover_movies_genre' : 'discover_tv_genre',
            ),
            if (movies)
              (studio, 'discover/movies/studio/420', 'discover_movies_studio')
            else
              (network, 'discover/tv/network/213', 'discover_tv_network'),
          ];
          for (final (facet, path, name) in browsed) {
            test('browses ${type.name} by ${facet.kind.name}', () async {
              final http = FakeSeerr(product: product)
                ..set('GET api/v1/$path', ok(fixture(name, product)));

              final page = valueOf(
                await discovery(http).browse(type, facet, page: 2),
              );

              expect(http.reads(path).single.query, {
                'page': ['2'],
              });
              final raw = _titles(name, product);
              expect(page.items, hasLength(raw.length));
              for (final (index, found) in page.items.indexed) {
                _expectMatches(found, raw[index]);
              }
              expect(page.page, 2);
              expect(http.writes, isEmpty);
            });
          }
        }
      });
    }

    test('refuses a network for films and a studio for series', () async {
      final http = FakeSeerr();

      expect(
        failureOf(
          await discovery(http).browse(DiscoveryMediaType.movie, network),
        ),
        isA<Validation>(),
      );
      expect(
        failureOf(
          await discovery(http).browse(DiscoveryMediaType.series, studio),
        ),
        isA<Validation>(),
      );
      expect(http.requests, isEmpty);
    });

    test('reports a failure of the genres', () async {
      final http = FakeSeerr()
        ..set('GET api/v1/genres/tv', answered(500, '{"message":"x"}'));

      expect(
        failureOf(await discovery(http).genres(DiscoveryMediaType.series)),
        isA<ServerError>(),
      );
    });

    test('reports genres that are not a list', () async {
      final http = FakeSeerr()..set('GET api/v1/genres/tv', ok('{"a":1}'));

      expect(
        failureOf(await discovery(http).genres(DiscoveryMediaType.series)),
        isA<MalformedResponse>(),
      );
    });

    test('reports genres that are not JSON', () async {
      final http = FakeSeerr()..set('GET api/v1/genres/tv', ok('nope'));

      expect(
        failureOf(await discovery(http).genres(DiscoveryMediaType.series)),
        isA<MalformedResponse>(),
      );
    });

    test('reports a genre without a name', () async {
      final http = FakeSeerr()..set('GET api/v1/genres/tv', ok('[{"id":1}]'));

      expect(
        failureOf(await discovery(http).genres(DiscoveryMediaType.series)),
        isA<MalformedResponse>(),
      );
    });

    test('reports a failure of a browse', () async {
      final http = FakeSeerr()
        ..set(
          'GET api/v1/discover/tv/genre/18',
          answered(404, '{"status":404,"message":"Not found"}'),
        );

      expect(
        failureOf(
          await discovery(http).browse(DiscoveryMediaType.series, genre),
        ),
        isA<NotFound>(),
      );
    });
  });

  group('ranked shelves', () {
    final today = DateTime(2026, 12, 27);

    RankedDiscovery ranked(DiscoveryProvider provider) =>
        provider as RankedDiscovery;

    for (final (type, path, name) in [
      (DiscoveryMediaType.movie, 'discover/movies', 'discover_movies'),
      (DiscoveryMediaType.series, 'discover/tv', 'discover_tv'),
    ]) {
      test(
        'asks for the highest rated ${type.name} with enough votes',
        () async {
          final http = FakeSeerr()..set('GET api/v1/$path', ok(fixture(name)));

          final page = valueOf(
            await ranked(discovery(http))
                .ranked(type, DiscoveryOrder.topRated, today: today),
          );

          expect(http.reads(path).single.query, {
            'page': ['1'],
            'sortBy': ['vote_average.desc'],
            'voteCountGte': ['200'],
          });
          final wire = _titles(name);
          expect(page.items, hasLength(wire.length));
          for (final (index, found) in page.items.indexed) {
            _expectMatches(found, wire[index]);
          }
          expect(http.writes, isEmpty);
        },
      );
    }

    for (final (type, path, name) in [
      (DiscoveryMediaType.movie, 'discover/movies', 'discover_movies'),
      (DiscoveryMediaType.series, 'discover/tv', 'discover_tv'),
    ]) {
      test(
        'reads a ranked result that names no media type as ${type.name}',
        () async {
          final wire = results(name);
          final http = FakeSeerr()
            ..set(
              'GET api/v1/$path',
              json({
                ...recorded(name),
                'results': [
                  for (final result in wire)
                    {
                      for (final MapEntry(:key, :value) in result.entries)
                        if (key != 'mediaType') key: value,
                    },
                ],
              }),
            );

          final page = valueOf(
            await ranked(discovery(http))
                .ranked(type, DiscoveryOrder.topRated, today: today),
          );

          expect(page.items, hasLength(wire.length));
          expect(
            page.items.map((title) => title.mediaType),
            everyElement(type),
          );
        },
      );
    }

    test('asks for films of the last 14 days, newest first', () async {
      final http = FakeSeerr()
        ..set('GET api/v1/discover/movies', ok(fixture('discover_movies')));

      valueOf(
        await ranked(discovery(http)).ranked(
          DiscoveryMediaType.movie,
          DiscoveryOrder.justReleased,
          today: today,
          page: 2,
        ),
      );

      expect(http.reads('discover/movies').single.query, {
        'page': ['2'],
        'sortBy': ['primary_release_date.desc'],
        'primaryReleaseDateGte': ['2026-12-13'],
        'primaryReleaseDateLte': ['2026-12-27'],
      });
    });

    test('asks for series first aired in the last 14 days', () async {
      final http = FakeSeerr()
        ..set('GET api/v1/discover/tv', ok(fixture('discover_tv')));

      valueOf(
        await ranked(discovery(http)).ranked(
          DiscoveryMediaType.series,
          DiscoveryOrder.justReleased,
          today: DateTime(2027, 1, 5),
        ),
      );

      expect(http.reads('discover/tv').single.query, {
        'page': ['1'],
        'sortBy': ['first_air_date.desc'],
        'firstAirDateGte': ['2026-12-22'],
        'firstAirDateLte': ['2027-01-05'],
      });
    });

    test('every product of a recent version can rank', () {
      for (final product in Product.values) {
        expect(
          ranked(discovery(FakeSeerr(product: product))).ranksTitles,
          isTrue,
          reason: product.label,
        );
      }
    });

    test('Overseerr from 1.33.0 and Jellyseerr from 2.0.0 can', () {
      for (final (product, version) in [
        (Product.overseerr, '1.33.0'),
        (Product.jellyseerr, '2.0.0'),
      ]) {
        expect(
          ranked(discovery(FakeSeerr(product: product), version: version))
              .ranksTitles,
          isTrue,
          reason: product.label,
        );
      }
    });

    test('Overseerr before 1.33 and Jellyseerr before 2.0 cannot', () async {
      for (final (product, version) in [
        (Product.overseerr, '1.32.5'),
        (Product.jellyseerr, '1.9.2'),
      ]) {
        final http = FakeSeerr(product: product);
        final provider = discovery(http, version: version);

        expect(ranked(provider).ranksTitles, isFalse, reason: product.label);
        expect(
          failureOf(
            await ranked(provider).ranked(
              DiscoveryMediaType.movie,
              DiscoveryOrder.topRated,
              today: today,
            ),
          ),
          isA<Validation>(),
        );
        expect(http.requests, isEmpty);
      }
    });

    test('reports a failure of the server', () async {
      final http = FakeSeerr()
        ..set('GET api/v1/discover/movies', answered(500, '{"message":"x"}'));

      expect(
        failureOf(
          await ranked(discovery(http)).ranked(
            DiscoveryMediaType.movie,
            DiscoveryOrder.topRated,
            today: today,
          ),
        ),
        isA<ServerError>(),
      );
    });
  });

  group('related', () {
    const show = DiscoveryRef(
      mediaType: DiscoveryMediaType.series,
      tmdbId: 1100,
    );

    test('lists the recommendations of a series', () async {
      final http = FakeSeerr()
        ..set('GET api/v1/tv/1100/recommendations', ok(fixture('discover_tv')));

      final page = valueOf(await discovery(http).related(show));

      expect(http.reads('tv/1100/recommendations').single.query, {
        'page': ['1'],
      });
      final wire = _titles('discover_tv');
      expect(page.items, hasLength(wire.length));
      for (final (index, found) in page.items.indexed) {
        _expectMatches(found, wire[index]);
      }
      expect(http.writes, isEmpty);
    });

    test('reads a result that names no media type as a series', () async {
      final bare = [
        for (final result in results('discover_tv'))
          {...result}..remove('mediaType'),
      ];
      final http = FakeSeerr()
        ..set(
          'GET api/v1/tv/1100/recommendations',
          json({...recorded('discover_tv'), 'results': bare}),
        );

      final page = valueOf(await discovery(http).related(show, page: 2));

      expect(http.reads('tv/1100/recommendations').single.query, {
        'page': ['2'],
      });
      expect(page.items, hasLength(bare.length));
      expect(
        page.items.every(
          (found) => found.mediaType == DiscoveryMediaType.series,
        ),
        isTrue,
      );
    });

    test('reports a failure', () async {
      final http = FakeSeerr()
        ..set(
          'GET api/v1/tv/1100/recommendations',
          answered(404, '{"status":404,"message":"Not found"}'),
        );

      expect(failureOf(await discovery(http).related(show)), isA<NotFound>());
    });
  });

  group('search', () {
    test('keeps movies and series only', () async {
      final http = FakeSeerr()
        ..set(
          'GET api/v1/search',
          json({
            ...recorded('search'),
            'results': [
              {
                'id': 1,
                'mediaType': 'person',
                'name': 'A person',
                'knownFor': <Object?>[],
              },
              ...results('search'),
              {'id': 2, 'mediaType': 'collection', 'title': 'A collection'},
            ],
          }),
        );

      final page = valueOf(await discovery(http).search('night'));

      final wire = _titles('search');
      expect(page.items.map((found) => found.tmdbId), [
        for (final result in wire) result['id'],
      ]);
      expect(page.hasMore, isTrue);
    });

    for (final product in Product.values) {
      test('shows what ${product.label} knows of a title', () async {
        final http = FakeSeerr(product: product)
          ..set('GET api/v1/search', ok(fixture('search_requested', product)));

        final page = valueOf(await discovery(http).search('night', page: 2));

        expect(http.reads('search').single.query, {
          'query': ['night'],
          'page': ['2'],
        });
        for (final (index, found) in page.items.indexed) {
          _expectMatches(found, _titles('search_requested', product)[index]);
        }
        final known = page.items.first;
        expect(known.mediaId, isNotNull);
        final status =
            (_titles('search_requested', product).first['mediaInfo']!
                as Map<String, Object?>)['status'];
        expect(
          known.availability,
          status == 2 ? Availability.pending : Availability.processing,
        );
        expect(known.availability4k, Availability.unknown);
      });
    }

    test('hands the term to the client as typed', () async {
      const term = "a+b & c=d !'()* #1? 100% /é:";
      final http = FakeSeerr()..set('GET api/v1/search', ok(fixture('search')));

      valueOf(await discovery(http).search(term));

      expect(http.reads('search').single.query['query'], [term]);
    });

    test('reports a failure', () async {
      final http = FakeSeerr()
        ..set(
          'GET api/v1/search',
          answered(500, '{"message":"Unable to retrieve search results."}'),
        );

      expect(
        failureOf(await discovery(http).search('night')),
        isA<ServerError>(),
      );
    });

    test('reports an answer that is not a page', () async {
      final http = FakeSeerr()..set('GET api/v1/search', ok('{"results":3}'));

      expect(
        failureOf(await discovery(http).search('night')),
        isA<MalformedResponse>(),
      );
    });
  });

  group('detail', () {
    FakeSeerr server(
      String path,
      String name, [
      Product product = Product.seerr,
    ]) =>
        FakeSeerr(product: product)
          ..set('GET api/v1/$path', ok(fixture(name, product)));

    Future<DiscoveryTitle> movie(FakeSeerr http, int id) async => valueOf(
      await discovery(
        http,
      ).detail(DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: id)),
    );

    test('of a title the server does not know', () async {
      final found = await movie(server('movie/19', 'movie_unknown'), 19);
      final wire = recorded('movie_unknown');

      expect(found.tmdbId, 19);
      expect(found.title, wire['title']);
      expect(found.year, _year(wire['releaseDate']));
      expect(found.mediaId, isNull);
      expect(found.availability, Availability.unknown);
      expect(found.requestStatus, isNull);
      expect(found.requestStatus4k, isNull);
    });

    for (final product in Product.values) {
      test('of a requested movie on ${product.label}', () async {
        final found = await movie(
          server('movie/10331', 'movie_requested', product),
          10331,
        );
        final media =
            recorded('movie_requested', product)['mediaInfo']!
                as Map<String, Object?>;

        expect(found.mediaId, media['id']);
        expect(found.requestStatus, isNotNull);
        expect(found.requestStatus4k, isNull);
      });
    }

    test('of a series', () async {
      final found = valueOf(
        await discovery(server('tv/1100', 'tv')).detail(
          const DiscoveryRef(
            mediaType: DiscoveryMediaType.series,
            tmdbId: 1100,
          ),
        ),
      );
      final wire = recorded('tv');

      expect(found.mediaType, DiscoveryMediaType.series);
      expect(found.title, wire['name']);
      expect(found.year, _year(wire['firstAirDate']));
      expect(found.tvdbId, 75760);
      expect(found.requestStatus, RequestStatus.pending);
    });

    test('keeps the variants apart', () async {
      final found = await movie(server('movie/653', 'movie_4k'), 653);

      expect(found.availability, Availability.unknown);
      expect(found.availability4k, Availability.processing);
      expect(found.requestStatus, isNull);
      expect(found.requestStatus4k, RequestStatus.failed);
    });

    test('takes the newest request of a variant', () async {
      final wire = recorded('movie_requested');
      final media = wire['mediaInfo']! as Map<String, Object?>;
      final request =
          (media['requests']! as List<Object?>).first! as Map<String, Object?>;
      final http = FakeSeerr()
        ..set(
          'GET api/v1/movie/10331',
          json({
            ...wire,
            'mediaInfo': {
              ...media,
              'requests': [
                {...request, 'id': 31, 'status': 1},
                {...request, 'id': 30, 'status': 3},
                {...request, 'id': 32, 'status': 2, 'is4k': true},
              ],
            },
          }),
        );

      final found = await movie(http, 10331);

      expect(found.requestStatus, RequestStatus.pending);
      expect(found.requestStatus4k, RequestStatus.approved);
    });

    test('reports a title that does not exist', () async {
      final failure = failureOf(
        await discovery(FakeSeerr()).detail(
          const DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: 1),
        ),
      );

      expect(failure, isA<NotFound>());
    });
  });

  group('availability numbers', () {
    const unknown = Availability.unknown;
    const common = [
      unknown,
      unknown,
      Availability.pending,
      Availability.processing,
      Availability.partial,
      Availability.available,
    ];
    const blocklisted = Availability.blocklisted;
    const deleted = Availability.deleted;
    const current = [...common, blocklisted, deleted, unknown];
    final cases = <(Product, String), List<Availability>>{
      (Product.seerr, '3.5.2'): current,
      (Product.seerr, '3.0.0'): current,
      (Product.jellyseerr, '2.7.3'): current,
      (Product.jellyseerr, '2.0.0'): [...common, blocklisted],
      (Product.overseerr, '1.35.0'): [...common, deleted, unknown, unknown],
      (Product.overseerr, '1.34.0'): [...common, unknown, unknown],
    };

    for (final MapEntry(key: (product, version), value: expected)
        in cases.entries) {
      test('of ${product.label} $version', () async {
        final wire = recorded('movie_requested', product);
        final media = wire['mediaInfo']! as Map<String, Object?>;
        for (final (number, availability) in expected.indexed) {
          final http = FakeSeerr(product: product)
            ..set(
              'GET api/v1/movie/10331',
              json({
                ...wire,
                'mediaInfo': {...media, 'status': 1, 'status4k': number},
              }),
            )
            ..set(
              'GET api/v1/search',
              json({
                'page': 1,
                'totalPages': 1,
                'totalResults': 1,
                'results': [
                  {
                    ..._titles('search_requested', product).first,
                    'mediaInfo': {...media, 'status': number, 'status4k': 1},
                  },
                ],
              }),
            );
          final provider = discovery(http, version: version);

          final detail = valueOf(await provider.detail(_film));
          final found = valueOf(await provider.search('night')).items.single;

          expect(detail.availability4k, availability, reason: '4K $number');
          expect(detail.availability, unknown);
          expect(found.availability, availability, reason: '$number');
          expect(found.availability4k, unknown);
        }
      });
    }

    test('leaves a title Overseerr deleted requestable', () async {
      final wire = recorded('movie_requested', Product.overseerr);
      final http = FakeSeerr(product: Product.overseerr)
        ..set(
          'GET api/v1/movie/10331',
          json({
            ...wire,
            'mediaInfo': {
              ...wire['mediaInfo']! as Map<String, Object?>,
              'status': 6,
            },
          }),
        );

      final found = valueOf(await discovery(http).detail(_film));

      expect(found.availability, Availability.deleted);
      expect(found.availability.blocksRequest, isFalse);
    });

    test('blocks a blocklisted title in both variants', () async {
      final http = FakeSeerr()
        ..set('GET api/v1/movie/961', ok(fixture('movie_blocklisted')));

      final found = valueOf(
        await discovery(http).detail(
          const DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: 961),
        ),
      );

      expect(found.availability.blocksRequest, isTrue);
      expect(found.availability4k.blocksRequest, isTrue);
    });
  });
}
