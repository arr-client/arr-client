import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/src/adapters/discovery.dart';
import 'package:seerr/src/adapters/facts.dart';

import '../allow_list.dart';
import 'support.dart';

const _film = DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: 155);
const _requested = DiscoveryRef(
  mediaType: DiscoveryMediaType.movie,
  tmdbId: 10331,
);

typedef _Wire = Map<String, Object?>;

Future<TitleFacts> _read(
  Product product,
  DiscoveryRef ref,
  String name, {
  _Wire Function(_Wire wire)? change,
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

List<_Wire> _regions(_Wire wire) => [
  for (final entry in wire['watchProviders']! as List<Object?>) entry! as _Wire,
];

_Wire _region(_Wire wire, String code) =>
    _regions(wire).firstWhere((entry) => entry['iso_3166_1'] == code);

List<_Wire> _group(_Wire region, String key) => [
  for (final entry in (region[key] as List<Object?>?) ?? const [])
    entry! as _Wire,
];

List<(int, String)> _expected(_Wire region, String key) {
  final entries = _group(region, key);
  final order = [for (var i = 0; i < entries.length; i++) (i, entries[i])]
    ..sort((a, b) {
      final byPriority = (a.$2['displayPriority']! as int).compareTo(
        b.$2['displayPriority']! as int,
      );
      return byPriority != 0 ? byPriority : a.$1.compareTo(b.$1);
    });
  return [
    for (final (_, entry) in order)
      (entry['id']! as int, entry['name']! as String),
  ];
}

List<(int, String)> _shown(List<WatchProvider> providers) => [
  for (final provider in providers) (provider.id, provider.name),
];

WatchRegion _listed(TitleFacts facts, String code) =>
    facts.watch.firstWhere((region) => region.code == code);

_Wire _provider(int id, int priority, {String? name}) => {
  'id': id,
  'displayPriority': priority,
  'logoPath': '/redacted/$id.png',
  'name': name ?? 'Service $id',
};

_Wire _with(_Wire wire, List<_Wire> regions) => {
  ...wire,
  'watchProviders': regions,
};

void main() {
  for (final product in [Product.seerr, Product.jellyseerr]) {
    group('${product.label} ${product.version}', () {
      final series = product == Product.seerr ? 'tv_credits' : 'tv';
      final seriesRef = DiscoveryRef(
        mediaType: DiscoveryMediaType.series,
        tmdbId: product == Product.seerr ? 1396 : 66732,
      );

      for (final (name, ref) in [
        ('movie_credits', _film),
        (series, seriesRef),
      ]) {
        test('reads every listed region of the recorded $name', () async {
          final wire = recorded(name, product);
          final facts = await _read(product, ref, name);

          final listed = [
            for (final entry in _regions(wire))
              if (_group(entry, 'flatrate').isNotEmpty ||
                  _group(entry, 'buy').isNotEmpty)
                entry['iso_3166_1'],
          ];
          expect(listed, isNotEmpty);
          expect([for (final region in facts.watch) region.code], listed);
        });

        test('the cast read hands on the same regions, $name', () async {
          final wire = recorded(name, product);
          final path = ref.mediaType == DiscoveryMediaType.movie
              ? 'movie'
              : 'tv';
          final http = FakeSeerr(product: product)
            ..set('GET api/v1/$path/${ref.tmdbId}', json(wire));
          final adapter = SeerrDiscoveryAdapter(contextOf(http));

          final read = valueOf(await adapter.castAndTrailer(ref));
          final facts = await _read(product, ref, name);

          expect(read.watch, isNotEmpty);
          expect(
            [for (final region in read.watch) region.code],
            [for (final region in facts.watch) region.code],
          );
          expect(
            _shown(_listed(TitleFacts(watch: read.watch), 'AU').stream),
            _shown(_listed(facts, 'AU').stream),
          );
        });

        test('reads the services of one region in order, $name', () async {
          final wire = recorded(name, product);
          final facts = await _read(product, ref, name);
          final au = _region(wire, 'AU');
          final shown = _listed(facts, 'AU');

          expect(_shown(shown.stream), _expected(au, 'flatrate'));
          expect(_shown(shown.buy), _expected(au, 'buy'));
          expect(shown.stream, isNotEmpty);
          expect(shown.buy.isNotEmpty, _group(au, 'buy').isNotEmpty);
          expect(au['link'], startsWith('https://redacted.invalid/'));
          expect(shown.link, isNull);
        });

        test(
          'keeps the order of the wire inside one priority, $name',
          () async {
            final facts = await _read(
              product,
              ref,
              name,
              change: (wire) => _with(wire, [
                {
                  'iso_3166_1': 'AU',
                  'link': 'https://redacted.invalid/1',
                  'flatrate': [
                    _provider(3, 5),
                    _provider(1, 5),
                    _provider(2, 5),
                  ],
                },
              ]),
            );

            expect(_listed(facts, 'AU').stream.map((p) => p.id), [3, 1, 2]);
          },
        );

        test('asks for a logo of each service, $name', () async {
          final wire = recorded(name, product);
          final facts = await _read(product, ref, name);
          final first = _group(_region(wire, 'AU'), 'flatrate').first;
          final shown = _listed(facts, 'AU').stream.first;

          expect(shown.logo, isNotNull);
          expect(
            shown.logo?.instancePath ?? shown.logo?.remoteUrl?.path,
            endsWith('${first['logoPath']}'),
          );
        });
      }

      test('a region that lists one group only keeps that group', () async {
        final wire = recorded(series, product);
        final one = _regions(wire).firstWhere(
          (entry) =>
              _group(entry, 'flatrate').isEmpty != _group(entry, 'buy').isEmpty,
        );
        final facts = await _read(product, seriesRef, series);
        final shown = _listed(facts, '${one['iso_3166_1']}');

        expect(_shown(shown.stream), _expected(one, 'flatrate'));
        expect(_shown(shown.buy), _expected(one, 'buy'));
        expect(shown.stream.isEmpty != shown.buy.isEmpty, isTrue);
      });

      test('shows nothing when the answer has no watchProviders', () async {
        final facts = await _read(
          product,
          _film,
          'movie_credits',
          change: (wire) => {...wire}..remove('watchProviders'),
        );

        expect(facts.watch, isEmpty);
      });

      test('shows nothing when watchProviders is null or not a list', () async {
        for (final value in [null, 'AU', 3, <Object?>[], <String, Object?>{}]) {
          final facts = await _read(
            product,
            _film,
            'movie_credits',
            change: (wire) => {...wire, 'watchProviders': value},
          );
          expect(facts.watch, isEmpty, reason: '$value');
        }
      });

      test('leaves out a region with no service in it', () async {
        final facts = await _read(
          product,
          _film,
          'movie_credits',
          change: (wire) => _with(wire, [
            {
              'iso_3166_1': 'AU',
              'link': 'https://redacted.invalid/1',
              'buy': <Object?>[],
              'flatrate': <Object?>[],
            },
            {'iso_3166_1': 'NZ', 'link': 'https://redacted.invalid/2'},
          ]),
        );

        expect(facts.watch, isEmpty);
      });
    });
  }

  group('the older recorded answer, which sends no watchProviders', () {
    for (final product in Product.values) {
      test('${product.label} ${product.version} shows nothing', () async {
        final wire = recorded('movie_requested', product);
        expect(wire.containsKey('watchProviders'), isFalse);
        final facts = await _read(product, _requested, 'movie_requested');

        expect(facts.watch, isEmpty);
      });
    }
  });

  group('on an edited copy of the recorded answer', () {
    Future<TitleFacts> read(List<_Wire> regions) => _read(
      Product.seerr,
      _film,
      'movie_credits',
      change: (wire) => _with(wire, regions),
    );

    test('orders by display priority and puts a missing one last', () async {
      final facts = await read([
        {
          'iso_3166_1': 'AU',
          'link': 'https://redacted.invalid/1',
          'flatrate': [
            _provider(1, 30),
            {'id': 2, 'name': 'Unranked'},
            _provider(3, 10),
            _provider(4, 20),
          ],
          'buy': [_provider(5, 9), _provider(6, 2)],
        },
      ]);

      expect(_listed(facts, 'AU').stream.map((p) => p.id), [3, 4, 1, 2]);
      expect(_listed(facts, 'AU').buy.map((p) => p.id), [6, 5]);
    });

    test('drops a repeat, an unnamed service and a bad id', () async {
      final facts = await read([
        {
          'iso_3166_1': 'AU',
          'link': 'https://redacted.invalid/1',
          'flatrate': [
            _provider(1, 1, name: 'First'),
            _provider(1, 2, name: 'Again'),
            {'id': 2, 'displayPriority': 3, 'name': '   '},
            {'id': 3, 'displayPriority': 4},
            {'id': 'x', 'displayPriority': 5, 'name': 'Odd'},
            {'id': -1, 'displayPriority': 6, 'name': 'Negative'},
            _provider(4, 7, name: 'Fourth'),
            'not an object',
          ],
        },
      ]);

      expect(_shown(_listed(facts, 'AU').stream), [
        (1, 'First'),
        (4, 'Fourth'),
      ]);
    });

    test('keeps 12 services of a group at most', () async {
      final facts = await read([
        {
          'iso_3166_1': 'AU',
          'link': 'https://redacted.invalid/1',
          'flatrate': [for (var id = 0; id < 30; id++) _provider(id, 100 - id)],
          'buy': [for (var id = 0; id < 30; id++) _provider(id, id)],
        },
      ]);

      final shown = _listed(facts, 'AU');
      expect(shown.stream, hasLength(maxWatchProviders));
      expect(shown.buy, hasLength(maxWatchProviders));
      expect(shown.stream.first.id, 29);
      expect(shown.buy.map((p) => p.id), [for (var id = 0; id < 12; id++) id]);
    });

    test('keeps one entry for a region and drops a bad code', () async {
      final facts = await read([
        for (final code in ['AU', 'AU', 'au', 'AUS', 'A', '', 'NZ'])
          {
            'iso_3166_1': code,
            'link': 'https://redacted.invalid/1',
            'flatrate': [_provider(1, 1)],
          },
        {
          'iso_3166_1': 7,
          'flatrate': [_provider(1, 1)],
        },
        {
          'flatrate': [_provider(1, 1)],
        },
      ]);

      expect([for (final region in facts.watch) region.code], ['AU', 'NZ']);
    });

    test('keeps 300 regions at most', () async {
      String code(int number) =>
          '${String.fromCharCode(65 + number ~/ 26 % 26)}'
          '${String.fromCharCode(65 + number % 26)}';
      final facts = await read([
        for (var number = 0; number < 400; number++)
          {
            'iso_3166_1': code(number),
            'flatrate': [_provider(1, 1)],
          },
      ]);

      expect(facts.watch, hasLength(300));
    });

    test('keeps 300 regions when exactly 301 are sent', () async {
      String code(int number) =>
          '${String.fromCharCode(65 + number ~/ 26 % 26)}'
          '${String.fromCharCode(65 + number % 26)}';
      final facts = await read([
        for (var number = 0; number < 301; number++)
          {
            'iso_3166_1': code(number),
            'flatrate': [_provider(1, 1)],
          },
      ]);

      expect(facts.watch, hasLength(300));
      expect(facts.watch.last.code, code(299));
    });

    test('takes only an https link and otherwise offers none', () async {
      for (final (link, kept) in [
        ('https://www.themoviedb.org/movie/1/watch?locale=AU', true),
        ('https://themoviedb.org/movie/1/watch', true),
        ('https://WWW.THEMOVIEDB.ORG/movie/1/watch', true),
        ('https://www.themoviedb.org./movie/1/watch', false),
        ('https://themoviedb.org.evil.com/movie/1', false),
        ('https://evilthemoviedb.org/movie/1', false),
        ('https://evil.com/themoviedb.org', false),
        ('https://api.themoviedb.org/movie/1', false),
        ('https://www.themoviedb.org@evil.com/movie/1', false),
        ('https://evil.com@www.themoviedb.org/movie/1', false),
        ('https://user:pass@www.themoviedb.org/movie/1', false),
        ('https://www.themoviedb.org:8443/movie/1', false),
        ('https://www.themoviedb.org:443/movie/1', true),
        ('https://www.themoviedb.org:80/movie/1', false),
        ('http://www.themoviedb.org/movie/1', false),
        ('https://redacted.invalid/1', false),
        ('http://redacted.invalid/1', false),
        ('javascript:alert(1)', false),
        ('intent://x#Intent;end', false),
        ('/relative/path', false),
        ('', false),
        ('https://', false),
      ]) {
        final facts = await read([
          {
            'iso_3166_1': 'AU',
            'link': link,
            'flatrate': [_provider(1, 1)],
          },
        ]);
        expect(_listed(facts, 'AU').link != null, kept, reason: link);
      }
      final facts = await read([
        {
          'iso_3166_1': 'AU',
          'link': 3,
          'flatrate': [_provider(1, 1)],
        },
      ]);
      expect(_listed(facts, 'AU').link, isNull);
    });

    test(
      'does not read a rent list the recorded answers never carry',
      () async {
        final facts = await read([
          {
            'iso_3166_1': 'AU',
            'link': 'https://redacted.invalid/1',
            'rent': [_provider(9, 1)],
            'ads': [_provider(8, 1)],
            'free': [_provider(7, 1)],
          },
        ]);

        expect(facts.watch, isEmpty);
      },
    );

    test('asks for no logo of a service with a bad path', () async {
      final facts = await _read(
        Product.seerr,
        _film,
        'movie_credits',
        change: (wire) => _with(wire, [
          {
            'iso_3166_1': 'AU',
            'link': 'https://redacted.invalid/1',
            'flatrate': [
              {..._provider(1, 1), 'logoPath': '../../etc/passwd'},
              {..._provider(2, 2)}..remove('logoPath'),
              _provider(3, 3),
            ],
          },
        ]),
      );

      final logos = _listed(facts, 'AU').stream.map((p) => p.logo);
      expect(logos.map((logo) => logo == null), [true, true, false]);
    });
  });
}
