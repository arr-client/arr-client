import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

PeopleSearch _people(FakeSeerr http) => discovery(http) as PeopleSearch;

List<Map<String, Object?>> _persons(Product product) => [
  for (final result in results('search', product))
    if (result['mediaType'] == 'person') result,
];

Map<String, Object?> _page(List<Map<String, Object?>> results) => {
  ...recorded('search', Product.jellyseerr),
  'results': results,
};

FakeSeerr _serving(Map<String, Object?> body, {bool? cacheImages}) {
  final http = FakeSeerr(product: Product.jellyseerr)
    ..set('GET api/v1/search', json(body));
  if (cacheImages != null) {
    http.set(
      'GET api/v1/settings/public',
      json({
        ...recorded('settings_public_4k_cached', Product.jellyseerr),
        'cacheImages': cacheImages,
      }),
    );
  }
  return http;
}

void main() {
  group('people in a search', () {
    test('Jellyseerr 2.7.3 recorded three people and Seerr 3.5.2 none', () {
      expect(_persons(Product.jellyseerr), hasLength(3));
      expect(_persons(Product.seerr), isEmpty);
    });

    test(
      'are the recorded people in the order the server ranked them',
      () async {
        final http = FakeSeerr(product: Product.jellyseerr)
          ..set('GET api/v1/search', ok(fixture('search', Product.jellyseerr)));

        final found = valueOf(await _people(http).searchWithPeople('keanu'));

        final wire = _persons(Product.jellyseerr);
        expect(found.people.map((person) => person.id), [
          for (final person in wire) person['id'],
        ]);
        expect(found.people.map((person) => person.name), [
          for (final person in wire) person['name'],
        ]);
      },
    );

    test(
      'name one title each person is known for, the first that has a name',
      () async {
        final http = FakeSeerr(product: Product.jellyseerr)
          ..set('GET api/v1/search', ok(fixture('search', Product.jellyseerr)));

        final found = valueOf(await _people(http).searchWithPeople('keanu'));

        final wire = _persons(Product.jellyseerr);
        for (final (index, person) in found.people.indexed) {
          final known =
              (wire[index]['knownFor']! as List<Object?>).first!
                  as Map<String, Object?>;
          expect(
            person.knownFor,
            known[known['mediaType'] == 'movie' ? 'title' : 'name'],
          );
        }
      },
    );

    test('open the person page of the server that found them', () async {
      final http = FakeSeerr(product: Product.jellyseerr)
        ..set('GET api/v1/search', ok(fixture('search', Product.jellyseerr)));

      final found = valueOf(await _people(http).searchWithPeople('keanu'));

      for (final person in found.people) {
        expect(person.route.path, 'seerr/people/${person.id}');
        expect(person.route.instanceId, isNotEmpty);
      }
      expect(
        found.people.map((person) => person.route.instanceId).toSet(),
        hasLength(1),
      );
    });

    test('carry the photo only for the person the server gave one', () async {
      final http = FakeSeerr(product: Product.jellyseerr)
        ..set('GET api/v1/search', ok(fixture('search', Product.jellyseerr)));

      final found = valueOf(await _people(http).searchWithPeople('keanu'));

      final wire = _persons(Product.jellyseerr);
      expect(wire.map((person) => person['profilePath']), [
        isA<String>(),
        isNull,
        isNull,
      ]);
      expect(found.people[0].photo, isNotNull);
      expect(found.people[0].photo!.type, MediaImageType.headshot);
      expect(
        found.people[0].photo!.instancePath,
        endsWith('/w185${wire[0]['profilePath']}'),
      );
      expect(found.people[1].photo, isNull);
      expect(found.people[2].photo, isNull);
    });

    test(
      'load the photo from TMDB when the server does not cache images',
      () async {
        final http = _serving(
          recorded('search', Product.jellyseerr),
          cacheImages: false,
        );

        final found = valueOf(await _people(http).searchWithPeople('keanu'));

        final wire = _persons(Product.jellyseerr);
        expect(found.people[0].photo!.instancePath, isNull);
        expect(
          found.people[0].photo!.remoteUrl,
          Uri.https('image.tmdb.org', 't/p/w185${wire[0]['profilePath']}'),
        );
      },
    );

    test(
      'leave the titles exactly as a search without people returns them',
      () async {
        final plain = FakeSeerr(product: Product.jellyseerr)
          ..set('GET api/v1/search', ok(fixture('search', Product.jellyseerr)));
        final both = FakeSeerr(product: Product.jellyseerr)
          ..set('GET api/v1/search', ok(fixture('search', Product.jellyseerr)));

        final titles = valueOf(await discovery(plain).search('keanu'));
        final found = valueOf(await _people(both).searchWithPeople('keanu'));

        expect(found.titles.items.map((title) => title.tmdbId), [
          for (final title in titles.items) title.tmdbId,
        ]);
        expect(found.titles.hasMore, titles.hasMore);
        expect(found.titles.page, titles.page);
      },
    );

    test('cost no request beyond the one search', () async {
      final plain = FakeSeerr(product: Product.jellyseerr)
        ..set('GET api/v1/search', ok(fixture('search', Product.jellyseerr)));
      final both = FakeSeerr(product: Product.jellyseerr)
        ..set('GET api/v1/search', ok(fixture('search', Product.jellyseerr)));

      valueOf(await discovery(plain).search('keanu'));
      valueOf(await _people(both).searchWithPeople('keanu'));

      expect(both.reads('search'), hasLength(1));
      expect(both.requests.map((request) => request.path), [
        for (final request in plain.requests) request.path,
      ]);
      expect(both.writes, isEmpty);
    });

    test('are asked for the term and page given', () async {
      final http = FakeSeerr(product: Product.jellyseerr)
        ..set('GET api/v1/search', ok(fixture('search', Product.jellyseerr)));

      valueOf(await _people(http).searchWithPeople('keanu', page: 2));

      expect(http.reads('search').single.query, {
        'query': ['keanu'],
        'page': ['2'],
      });
    });

    test('are refused for a blank term without asking the server', () async {
      final http = FakeSeerr(product: Product.jellyseerr);

      expect(
        failureOf(await _people(http).searchWithPeople('  ')),
        isA<Validation>(),
      );
      expect(http.requests, isEmpty);
    });

    test('are none in a search that found only titles', () async {
      final http = FakeSeerr()..set('GET api/v1/search', ok(fixture('search')));

      final found = valueOf(await _people(http).searchWithPeople('night'));

      expect(found.people, isEmpty);
      expect(found.titles.items, isNotEmpty);
    });

    test('are left out when the server marks them adult', () async {
      final wire = _persons(Product.jellyseerr);
      final http = _serving(
        _page([
          {...wire[0], 'adult': true},
          wire[1],
        ]),
      );

      final found = valueOf(await _people(http).searchWithPeople('keanu'));

      expect(found.people.map((person) => person.id), [wire[1]['id']]);
    });

    test('keep a person whose adult flag is absent', () async {
      final wire = _persons(Product.jellyseerr);
      final http = _serving(
        _page([
          {...wire[0]}..remove('adult'),
        ]),
      );

      final found = valueOf(await _people(http).searchWithPeople('keanu'));

      expect(found.people.map((person) => person.id), [wire[0]['id']]);
    });

    test('have no known-for line when the server lists none', () async {
      final wire = _persons(Product.jellyseerr);
      final http = _serving(
        _page([
          {...wire[0]}..remove('knownFor'),
          {...wire[1], 'knownFor': <Object?>[]},
          {
            ...wire[2],
            'knownFor': [
              {'id': 1, 'mediaType': 'collection', 'name': 'A collection'},
            ],
          },
        ]),
      );

      final found = valueOf(await _people(http).searchWithPeople('keanu'));

      expect(found.people, hasLength(3));
      for (final person in found.people) {
        expect(person.knownFor, isNull);
      }
    });

    test(
      'are trimmed of the spaces around a name and a known-for title',
      () async {
        final wire = _persons(Product.jellyseerr);
        final known = (wire[0]['knownFor']! as List<Object?>)
            .cast<Map<String, Object?>>();
        final http = _serving(
          _page([
            {
              ...wire[0],
              'name': '  Padded Name \n',
              'knownFor': [
                {...known[0], 'name': '  Padded Title  '},
              ],
            },
            {
              ...wire[2],
              'knownFor': [
                {'id': 1, 'mediaType': 'movie', 'title': ' Padded Film '},
              ],
            },
          ]),
        );

        final found = valueOf(await _people(http).searchWithPeople('keanu'));

        expect(found.people[0].name, 'Padded Name');
        expect(found.people[0].knownFor, 'Padded Title');
        expect(found.people[1].knownFor, 'Padded Film');
      },
    );

    test(
      'have no photo when the server cannot say how images are served',
      () async {
        final http = FakeSeerr(product: Product.jellyseerr)
          ..set('GET api/v1/search', ok(fixture('search', Product.jellyseerr)))
          ..set(
            'GET api/v1/settings/public',
            answered(500, '{"message":"no"}'),
          );

        final found = valueOf(await _people(http).searchWithPeople('keanu'));

        expect(found.people, hasLength(3));
        for (final person in found.people) {
          expect(person.photo, isNull);
        }
        expect(found.titles.items, isNotEmpty);
      },
    );

    test('skip a known-for entry without a name for the next one', () async {
      final wire = _persons(Product.jellyseerr);
      final known = (wire[0]['knownFor']! as List<Object?>)
          .cast<Map<String, Object?>>();
      final http = _serving(
        _page([
          {
            ...wire[0],
            'knownFor': [
              {...known[0]}..remove('name'),
              known[1],
            ],
          },
        ]),
      );

      final found = valueOf(await _people(http).searchWithPeople('keanu'));

      expect(found.people.single.knownFor, known[1]['name']);
    });

    test('are dropped when they have no name or no id, and the search still answers', () async {
      final wire = _persons(Product.jellyseerr);
      final http = _serving(
        _page([
          ...results(
            'search',
            Product.jellyseerr,
          ).where((result) => result['mediaType'] != 'person'),
          {...wire[0]}..remove('name'),
          {...wire[1], 'name': '   '},
          {...wire[2]}..remove('id'),
        ]),
      );

      final found = valueOf(await _people(http).searchWithPeople('keanu'));

      expect(found.people, isEmpty);
      expect(found.titles.items, isNotEmpty);
    });

    test('appear once when the server repeats one', () async {
      final wire = _persons(Product.jellyseerr);
      final http = _serving(_page([wire[0], wire[1], wire[0]]));

      final found = valueOf(await _people(http).searchWithPeople('keanu'));

      expect(found.people.map((person) => person.id), [
        wire[0]['id'],
        wire[1]['id'],
      ]);
    });

    test('keep every person the server sends, for the screen to cap', () async {
      final wire = _persons(Product.jellyseerr);
      final http = _serving(
        _page([
          for (var index = 0; index < 12; index++)
            {...wire[index % 3], 'id': 100 + index},
        ]),
      );

      final found = valueOf(await _people(http).searchWithPeople('keanu'));

      expect(found.people.map((person) => person.id), [
        for (var index = 0; index < 12; index++) 100 + index,
      ]);
    });

    test('are found in a response that holds only people', () async {
      final http = _serving(_page(_persons(Product.jellyseerr)));

      final found = valueOf(await _people(http).searchWithPeople('keanu'));

      expect(found.titles.items, isEmpty);
      expect(found.people, hasLength(3));
      expect(found.people.first.photo, isNotNull);
    });

    test('are not mistaken for titles by a search without people', () async {
      final http = FakeSeerr(product: Product.jellyseerr)
        ..set('GET api/v1/search', ok(fixture('search', Product.jellyseerr)));

      final page = valueOf(await discovery(http).search('keanu'));

      expect(
        page.items.map((title) => title.mediaType),
        everyElement(
          anyOf(DiscoveryMediaType.movie, DiscoveryMediaType.series),
        ),
      );
    });

    test('reports a failure like the plain search', () async {
      final http = FakeSeerr()
        ..set(
          'GET api/v1/search',
          answered(500, '{"message":"Unable to retrieve search results."}'),
        );

      expect(
        failureOf(await _people(http).searchWithPeople('keanu')),
        isA<ServerError>(),
      );
    });

    test('reports an answer that is not a page', () async {
      final http = FakeSeerr()..set('GET api/v1/search', ok('{"results":3}'));

      expect(
        failureOf(await _people(http).searchWithPeople('keanu')),
        isA<MalformedResponse>(),
      );
    });
  });
}
