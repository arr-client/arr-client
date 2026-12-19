import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/src/adapters/discovery.dart';
import 'package:seerr/src/adapters/facts.dart';

import '../allow_list.dart';
import 'support.dart';

const _film = DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: 155);
const _show = DiscoveryRef(mediaType: DiscoveryMediaType.series, tmdbId: 1396);
const _requested = DiscoveryRef(
  mediaType: DiscoveryMediaType.movie,
  tmdbId: 10331,
);

Future<TitleFacts> _read(
  Product product,
  DiscoveryRef ref,
  String name, {
  Map<String, Object?> Function(Map<String, Object?> wire)? change,
}) async {
  final wire = recorded(name, product);
  final path = ref.mediaType == DiscoveryMediaType.movie ? 'movie' : 'tv';
  final http = FakeSeerr(product: product)
    ..set(
      'GET api/v1/$path/${ref.tmdbId}',
      json(change == null ? wire : change(wire)),
    );
  final adapter = SeerrDiscoveryAdapter(contextOf(http));
  final detail = valueOf(await adapter.detailWithStanding(ref));
  expect(http.writes, isEmpty);
  for (final read in http.requests) {
    expect(allowList.permits(read), isTrue, reason: read.path);
  }
  return detail.facts;
}

void main() {
  for (final product in [Product.seerr, Product.jellyseerr]) {
    group('${product.label} ${product.version}', () {
      test('reads the facts of a movie from the recorded answer', () async {
        final wire = recorded('movie_credits', product);
        final facts = await _read(product, _film, 'movie_credits');

        expect(facts.overview, wire['overview']);
        expect(facts.tagline, wire['tagline']);
        expect(facts.runtimeMinutes, 152);
        expect(facts.status, TitleStatus.released);
        expect(facts.releaseDate, DateTime(2008, 7, 16));
        expect(
          [for (final genre in facts.genres) (genre.id, genre.name)],
          [
            for (final genre in wire['genres']! as List<Object?>)
              (
                (genre! as Map<String, Object?>)['id'],
                (genre as Map<String, Object?>)['name'],
              ),
          ],
        );
        expect(facts.genres.map((genre) => genre.kind).toSet(), {
          DiscoveryFacetKind.genre,
        });
        expect(
          [for (final studio in facts.studios) (studio.id, studio.name)],
          [
            for (final company in wire['productionCompanies']! as List<Object?>)
              (
                (company! as Map<String, Object?>)['id'],
                (company as Map<String, Object?>)['name'],
              ),
          ],
        );
        expect(facts.studios.map((studio) => studio.kind).toSet(), {
          DiscoveryFacetKind.studio,
        });
        expect(facts.networks, isEmpty);
        expect(facts.backdrop?.type, MediaImageType.fanart);
        expect(
          facts.backdrop?.instancePath ?? facts.backdrop?.remoteUrl?.path,
          endsWith(wire['backdropPath']! as String),
        );
      });

      test(
        'shows no video the recorded site does not name as YouTube',
        () async {
          final facts = await _read(product, _film, 'movie_credits');

          expect(facts.videos, isEmpty);
        },
      );

      test('reads the facts of a series from the recorded answer', () async {
        final name = product == Product.seerr ? 'tv_credits' : 'tv';
        final ref = product == Product.seerr
            ? _show
            : const DiscoveryRef(
                mediaType: DiscoveryMediaType.series,
                tmdbId: 66732,
              );
        final wire = recorded(name, product);
        final facts = await _read(product, ref, name);

        expect(facts.overview, wire['overview']);
        expect(facts.tagline, wire['tagline']);
        expect(facts.status, TitleStatus.ended);
        expect(facts.runtimeMinutes, isNull);
        expect(
          facts.releaseDate,
          DateTime.parse(wire['firstAirDate']! as String),
        );
        expect(facts.genres, isNotEmpty);
        expect(facts.studios, isEmpty);
        expect(
          [
            for (final network in facts.networks)
              (network.kind, network.id, network.name),
          ],
          [
            for (final network in wire['networks']! as List<Object?>)
              (
                DiscoveryFacetKind.network,
                (network! as Map<String, Object?>)['id'],
                (network as Map<String, Object?>)['name'],
              ),
          ],
        );
        expect(facts.networks, isNotEmpty);
        expect(facts.backdrop, isNotNull);
      });

      test(
        'on an edited copy, drops a facet without an id or a name and a repeat',
        () async {
          final facts = await _read(
            product,
            _film,
            'movie_credits',
            change: (wire) => {
              ...wire,
              'genres': [
                {'id': 1, 'name': 'First'},
                {'id': 1, 'name': 'Again'},
                {'id': 'x', 'name': 'Odd'},
                {'id': 2},
                {'id': 3, 'name': '  '},
                {'id': 4, 'name': 'Fourth'},
              ],
              'productionCompanies': [
                for (var id = 0; id < 40; id++)
                  {'id': id, 'name': 'Studio $id'},
              ],
            },
          );
          expect(facts.genres.map((genre) => genre.id), [1, 4]);
          expect(facts.studios, hasLength(maxTitleFacets));
        },
      );
    });
  }

  for (final product in Product.values) {
    group('${product.label} ${product.version}, the older shape', () {
      test('keeps what the answer has and leaves the rest out', () async {
        final wire = recorded('movie_requested', product);
        final facts = await _read(product, _requested, 'movie_requested');

        expect(facts.overview, wire['overview']);
        expect(facts.backdrop, isNotNull);
        expect(facts.releaseDate, isNotNull);
        expect(facts.tagline, wire['tagline']);
        expect(facts.genres, isEmpty);
        expect(facts.runtimeMinutes, isNull);
        expect(facts.status, TitleStatus.unknown);
        expect(facts.videos, isEmpty);
      });

      test('on an edited copy of the recorded answer, treats null and blank fields as missing', () async {
        final facts = await _read(
          product,
          _requested,
          'movie_requested',
          change: (wire) => {
            ...wire,
            'overview': null,
            'tagline': '   ',
            'genres': null,
            'runtime': 0,
            'status': null,
            'backdropPath': null,
            'releaseDate': '',
            'relatedVideos': null,
          },
        );

        expect(facts.overview, isNull);
        expect(facts.tagline, isNull);
        expect(facts.genres, isEmpty);
        expect(facts.runtimeMinutes, isNull);
        expect(facts.status, TitleStatus.unknown);
        expect(facts.backdrop, isNull);
        expect(facts.releaseDate, isNull);
        expect(facts.videos, isEmpty);
      });
    });
  }

  group('videos, on an edited copy of the recorded answer', () {
    Map<String, Object?> video(Map<String, Object?> changes) => {
      ...((recorded('movie_credits')['relatedVideos']! as List<Object?>).first!
          as Map<String, Object?>),
      ...changes,
    };

    Future<TitleFacts> withVideos(List<Map<String, Object?>> videos) => _read(
      Product.seerr,
      _film,
      'movie_credits',
      change: (wire) => {...wire, 'relatedVideos': videos},
    );

    test('keeps a YouTube trailer and teaser and builds the address', () async {
      final facts = await withVideos([
        video({'site': 'YouTube', 'type': 'Teaser', 'key': 'abcDEF_123'}),
        video({
          'site': 'YouTube',
          'type': 'Trailer',
          'key': 'zyxWVU-987',
          'url': 'https://evil.example/x',
        }),
      ]);

      expect(
        [for (final v in facts.videos) (v.kind, '${v.url}')],
        [
          (VideoKind.trailer, 'https://www.youtube.com/watch?v=zyxWVU-987'),
          (VideoKind.teaser, 'https://www.youtube.com/watch?v=abcDEF_123'),
        ],
      );
    });

    test('drops other sites, other kinds and a key that is no id', () async {
      final facts = await withVideos([
        video({'site': 'Vimeo', 'type': 'Trailer', 'key': 'abcDEF_123'}),
        video({'site': 'YouTube', 'type': 'Clip', 'key': 'abcDEF_123'}),
        video({'site': 'YouTube', 'type': 'Trailer', 'key': 'a/b?c=d&e'}),
        video({'site': 'YouTube', 'type': 'Trailer', 'key': null}),
      ]);

      expect(facts.videos, isEmpty);
    });
  });

  group('status words, on an edited copy of the recorded answer', () {
    Future<TitleStatus> statusOf(String status) async => (await _read(
      Product.seerr,
      _film,
      'movie_credits',
      change: (wire) => {...wire, 'status': status},
    )).status;

    test('maps what Seerr and TMDB say', () async {
      expect(await statusOf('Released'), TitleStatus.released);
      expect(await statusOf('Post Production'), TitleStatus.inProduction);
      expect(await statusOf('In Production'), TitleStatus.inProduction);
      expect(await statusOf('Planned'), TitleStatus.planned);
      expect(await statusOf('Rumored'), TitleStatus.planned);
      expect(await statusOf('Returning Series'), TitleStatus.airing);
      expect(await statusOf('Ended'), TitleStatus.ended);
      expect(await statusOf('Canceled'), TitleStatus.cancelled);
      expect(await statusOf('Something new'), TitleStatus.unknown);
    });
  });

  test(
    'on an edited copy of the recorded answer, a long synopsis is kept whole',
    () async {
      final long = List.filled(400, 'word').join(' ');
      final facts = await _read(
        Product.seerr,
        _film,
        'movie_credits',
        change: (wire) => {...wire, 'overview': long},
      );

      expect(facts.overview, long);
    },
  );

  test('on an edited copy of the recorded answer, control characters are replaced and line breaks kept', () async {
    final facts = await _read(
      Product.seerr,
      _film,
      'movie_credits',
      change: (wire) => {...wire, 'overview': 'one\r\ntwo\u0007\n\n\n\nthree'},
    );

    expect(facts.overview, 'one\ntwo\u{fffd}\n\nthree');
  });
}
