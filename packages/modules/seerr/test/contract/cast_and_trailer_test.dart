import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/src/adapters/discovery.dart';

import '../allow_list.dart';
import 'support.dart';

const _seerrShow = DiscoveryRef(
  mediaType: DiscoveryMediaType.series,
  tmdbId: 1396,
);

const _jellyseerrShow = DiscoveryRef(
  mediaType: DiscoveryMediaType.series,
  tmdbId: 66732,
);

List<Map<String, Object?>> _wireCast(Map<String, Object?> wire) => [
  for (final entry
      in ((wire['credits']! as Map<String, Object?>)['cast']! as List<Object?>))
    entry! as Map<String, Object?>,
];

Future<(TitleCastAndTrailer, FakeSeerr)> _read(
  Product product, {
  Map<String, Object?> Function(Map<String, Object?> wire)? change,
}) async {
  final name = product == Product.seerr ? 'tv_credits' : 'tv';
  final ref = product == Product.seerr ? _seerrShow : _jellyseerrShow;
  final wire = recorded(name, product);
  final http = FakeSeerr(product: product)
    ..set(
      'GET api/v1/tv/${ref.tmdbId}',
      json(change == null ? wire : change(wire)),
    );
  final adapter = SeerrDiscoveryAdapter(contextOf(http));
  final read = valueOf(await adapter.castAndTrailer(ref));
  expect(http.writes, isEmpty);
  for (final request in http.requests) {
    expect(allowList.permits(request), isTrue, reason: request.path);
  }
  return (read, http);
}

Map<String, Object?> _video(Product product, Map<String, Object?> changes) => {
  ...((recorded(
                product == Product.seerr ? 'tv_credits' : 'tv',
                product,
              )['relatedVideos']!
              as List<Object?>)
          .first!
      as Map<String, Object?>),
  ...changes,
};

void main() {
  for (final product in [Product.seerr, Product.jellyseerr]) {
    group('${product.label} ${product.version}', () {
      final name = product == Product.seerr ? 'tv_credits' : 'tv';

      test('reads the cast of a series in the recorded order', () async {
        final wire = recorded(name, product);
        final (read, _) = await _read(product);
        final expected = _wireCast(wire).take(40).toList();

        expect(read.cast, isNotEmpty);
        expect(read.cast.length, expected.length);
        expect(
          [for (final credit in read.cast) credit.character],
          [for (final entry in expected) entry['character']],
        );
        expect(
          [for (final credit in read.cast) credit.route.path],
          [for (final entry in expected) 'seerr/people/${entry['id']}'],
        );
        expect(read.cast.first.photo?.type, MediaImageType.headshot);
        for (final credit in read.cast) {
          expect(credit.route.instanceId, isNotEmpty);
        }
      });

      test('reads one title and no person', () async {
        final (_, http) = await _read(product);

        expect(http.requests.where((r) => r.path.contains('person')), isEmpty);
        expect(http.requests.where((r) => r.path.contains('auth')), isEmpty);
        expect(http.requests.where((r) => r.path.contains('/tv/')).length, 1);
      });

      test('has no trailer where the recorded site is not YouTube', () async {
        final (read, _) = await _read(product);

        expect(read.trailer, isNull);
      });

      test('builds the trailer address from a YouTube key', () async {
        final (read, _) = await _read(
          product,
          change: (wire) => {
            ...wire,
            'relatedVideos': [
              _video(product, {
                'site': 'YouTube',
                'type': 'Teaser',
                'key': 'abcDEF_123',
              }),
              _video(product, {
                'site': 'YouTube',
                'type': 'Trailer',
                'key': 'zyxWVU-987',
                'url': 'https://evil.example/x',
              }),
            ],
          },
        );

        expect('${read.trailer}', 'https://www.youtube.com/watch?v=zyxWVU-987');
      });

      test('has no trailer for a teaser, another site or a bad key', () async {
        final (read, _) = await _read(
          product,
          change: (wire) => {
            ...wire,
            'relatedVideos': [
              _video(product, {
                'site': 'YouTube',
                'type': 'Teaser',
                'key': 'abcDEF_123',
              }),
              _video(product, {
                'site': 'Vimeo',
                'type': 'Trailer',
                'key': 'abcDEF_123',
              }),
              _video(product, {
                'site': 'YouTube',
                'type': 'Trailer',
                'key': 'a/b?c=d&e',
              }),
            ],
          },
        );

        expect(read.trailer, isNull);
      });

      test('has no cast and no trailer when the answer has none', () async {
        final (read, _) = await _read(
          product,
          change: (wire) => {...wire, 'credits': null, 'relatedVideos': null},
        );

        expect(read.cast, isEmpty);
        expect(read.trailer, isNull);
      });
    });
  }

  test('a failed read is a failure, not an empty cast', () async {
    final http = FakeSeerr()..set('GET api/v1/tv/1396', answered(500, ''));
    final adapter = SeerrDiscoveryAdapter(contextOf(http));

    expect(
      failureOf(await adapter.castAndTrailer(_seerrShow)),
      isA<ServerError>(),
    );
  });
}
