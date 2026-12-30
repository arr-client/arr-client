import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/src/adapters/discovery.dart';
import 'package:seerr/src/adapters/extras.dart';

import 'support.dart';

const _film = DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: 155);
const _show = DiscoveryRef(mediaType: DiscoveryMediaType.series, tmdbId: 1396);

SeerrDiscoveryAdapter _adapter(FakeSeerr http) =>
    SeerrDiscoveryAdapter(contextOf(http));

Map<String, Object?> _object(Object? value) => value! as Map<String, Object?>;

List<Object?> _list(Object? value) => value! as List<Object?>;

String? _role(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

const _unreadable = '{"message":"Unable to retrieve this."}';

void main() {
  for (final product in [Product.seerr, Product.jellyseerr]) {
    group('${product.label} ${product.version}', () {
      test('lists the similar movies of a movie', () async {
        final http = FakeSeerr(product: product)
          ..set(
            'GET api/v1/movie/155/similar',
            ok(fixture('similar_movie', product)),
          );

        final page = valueOf(await _adapter(http).similar(_film, page: 1));

        expect(http.reads('movie/155/similar').single.query, {
          'page': ['1'],
        });
        final wire = results('similar_movie', product);
        expect(page.items, hasLength(wire.length));
        for (final (index, found) in page.items.indexed) {
          expect(found.tmdbId, wire[index]['id']);
          expect(found.mediaType, DiscoveryMediaType.movie);
          expect(found.title, wire[index]['title']);
        }
        expect(page.hasMore, isTrue);
        expect(http.writes, isEmpty);
      });

      test('asks for a later page of the similar movies', () async {
        final http = FakeSeerr(product: product)
          ..set(
            'GET api/v1/movie/155/similar',
            ok(fixture('similar_movie', product)),
          );

        final page = valueOf(await _adapter(http).similar(_film, page: 3));

        expect(http.reads('movie/155/similar').single.query, {
          'page': ['3'],
        });
        expect(page.page, 3);
      });

      test('reads a collection with the state of each part', () async {
        final http = FakeSeerr(
          product: product,
        )..set('GET api/v1/collection/263', ok(fixture('collection', product)));

        final collection = valueOf(await _adapter(http).collection(263));

        final wire = recorded('collection', product);
        expect(collection.id, 263);
        expect(collection.name, wire['name']);
        expect(collection.overview, wire['overview']);
        final parts = _list(wire['parts']);
        expect(collection.parts, hasLength(parts.length));
        for (final (index, part) in collection.parts.indexed) {
          final raw = _object(parts[index]);
          expect(part.tmdbId, raw['id']);
          expect(part.mediaType, DiscoveryMediaType.movie);
          expect(part.title, raw['title']);
        }
        expect(collection.parts[0].availability, Availability.processing);
        expect(collection.parts[1].availability, Availability.processing);
        expect(collection.parts[2].availability, Availability.blocklisted);
        expect(http.reads('collection/263').single.query, isEmpty);
        expect(http.writes, isEmpty);
      });

      test('reads a person', () async {
        final http = FakeSeerr(product: product)
          ..set('GET api/v1/person/525', ok(fixture('person', product)));

        final person = valueOf(await _adapter(http).person(525));

        final wire = recorded('person', product);
        expect(person.id, 525);
        expect(person.name, wire['name']);
        expect(person.birthday, DateTime.parse(wire['birthday']! as String));
        expect(person.deathday, isNull);
        expect(person.biography, wire['biography']);
        expect(person.placeOfBirth, wire['placeOfBirth']);
        expect(person.department, wire['knownForDepartment']);
        expect(http.reads('person/525').single.query, isEmpty);
      });

      test('reads the titles of a person as one list for the rail', () async {
        final http = FakeSeerr(product: product)
          ..set(
            'GET api/v1/person/525/combined_credits',
            ok(fixture('person_credits', product)),
          );

        final titles = valueOf(await _adapter(http).creditsOf(525));

        final wire = recorded('person_credits', product);
        final cast = _list(wire['cast']);
        final crew = _list(wire['crew']);
        expect(titles, hasLength(cast.length + crew.length));
        expect(
          [for (final title in titles) title.tmdbId],
          [
            for (final entry in [...cast, ...crew]) _object(entry)['id'],
          ],
        );
        expect(http.reads('person/525/combined_credits'), hasLength(1));
      });

      test('says why a person cannot be read for the rail', () async {
        final http = FakeSeerr(product: product)
          ..set(
            'GET api/v1/person/525/combined_credits',
            answered(404, fixture('unknown_route', product)),
          );

        expect(failureOf(await _adapter(http).creditsOf(525)), isA<NotFound>());
      });

      test('reads the titles of a person, cast and crew apart', () async {
        final http = FakeSeerr(product: product)
          ..set(
            'GET api/v1/person/525/combined_credits',
            ok(fixture('person_credits', product)),
          );

        final credits = valueOf(await _adapter(http).credits(525));

        final wire = recorded('person_credits', product);
        final cast = _list(wire['cast']);
        final crew = _list(wire['crew']);
        expect(credits.cast, hasLength(cast.length));
        expect(credits.crew, hasLength(crew.length));
        for (final (index, credit) in credits.cast.indexed) {
          final raw = _object(cast[index]);
          expect(credit.title.tmdbId, raw['id']);
          expect(credit.role, _role(raw['character']));
        }
        for (final (index, credit) in credits.crew.indexed) {
          final raw = _object(crew[index]);
          expect(credit.title.tmdbId, raw['id']);
          expect(credit.role, _role(raw['job']));
        }
        final dark = credits.crew.firstWhere(
          (credit) => credit.title.tmdbId == 49026,
        );
        expect(dark.title.availability, Availability.blocklisted);
        expect(
          credits.cast.any(
            (credit) => credit.title.mediaType == DiscoveryMediaType.series,
          ),
          isTrue,
        );
        expect(http.writes, isEmpty);
      });

      test(
        'names the directors, the cast and the collection of a movie',
        () async {
          final http = FakeSeerr(product: product)
            ..set('GET api/v1/movie/155', ok(fixture('movie_credits', product)))
            ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin', product)));

          final detail = valueOf(
            await _adapter(http).detailWithStanding(_film),
          );

          final wire = recorded('movie_credits', product);
          final credits = _object(wire['credits']);
          final cast = _list(credits['cast']);
          expect(detail.extras.cast, hasLength(40));
          expect(detail.extras.cast.first.person.id, _object(cast.first)['id']);
          expect(
            detail.extras.cast.first.person.name,
            _object(cast.first)['name'],
          );
          expect(
            detail.extras.cast.first.character,
            _object(cast.first)['character'],
          );
          final directors = [
            for (final member in _list(credits['crew']))
              if (_object(member)['job'] == 'Director') _object(member),
          ];
          expect(detail.extras.directors.map((person) => person.id), [
            for (final director in directors) director['id'],
          ]);
          expect(detail.extras.creators, isEmpty);
          expect(detail.extras.collection?.id, 263);
          expect(
            detail.extras.collection?.name,
            _object(wire['collection'])['name'],
          );
        },
      );
    });
  }

  group('Seerr 3.5.2 series', () {
    test('lists the similar series of a series', () async {
      final http = FakeSeerr()
        ..set('GET api/v1/tv/1396/similar', ok(fixture('similar_tv')));

      final page = valueOf(await _adapter(http).similar(_show));

      expect(http.reads('tv/1396/similar').single.query, {
        'page': ['1'],
      });
      final wire = results('similar_tv');
      expect(page.items, hasLength(wire.length));
      for (final (index, found) in page.items.indexed) {
        expect(found.tmdbId, wire[index]['id']);
        expect(found.mediaType, DiscoveryMediaType.series);
        expect(found.title, wire[index]['name']);
      }
    });

    test('names the creators of a series and no collection', () async {
      final http = FakeSeerr()
        ..set('GET api/v1/tv/1396', ok(fixture('tv_credits')))
        ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')));

      final detail = valueOf(await _adapter(http).detailWithStanding(_show));

      final wire = recorded('tv_credits');
      final made = _list(wire['createdBy']);
      expect(detail.extras.creators.map((person) => person.id), [
        for (final person in made) _object(person)['id'],
      ]);
      expect(detail.extras.directors, isEmpty);
      expect(detail.extras.collection, isNull);
      expect(detail.extras.cast, isNotEmpty);
    });
  });

  group('what a server that lacks a route answers', () {
    for (final product in [Product.seerr, Product.jellyseerr]) {
      test(
        '${product.label} answers 404 to a route it does not have',
        () async {
          final http = FakeSeerr(product: product)
            ..set(
              'GET api/v1/movie/155/similar',
              answered(404, fixture('unknown_route', product)),
            )
            ..set(
              'GET api/v1/collection/263',
              answered(404, fixture('unknown_route', product)),
            )
            ..set(
              'GET api/v1/person/525',
              answered(404, fixture('unknown_route', product)),
            )
            ..set(
              'GET api/v1/person/525/combined_credits',
              answered(404, fixture('unknown_route', product)),
            );
          final adapter = _adapter(http);

          expect(failureOf(await adapter.similar(_film)), isA<NotFound>());
          expect(failureOf(await adapter.collection(263)), isA<NotFound>());
          expect(failureOf(await adapter.person(525)), isA<NotFound>());
          expect(failureOf(await adapter.credits(525)), isA<NotFound>());
        },
      );
    }

    test('a server that answers 400 is a validation failure', () async {
      final http = FakeSeerr()
        ..set(
          'GET api/v1/movie/155/similar',
          answered(400, '{"message":"Unknown query parameter"}'),
        );

      expect(failureOf(await _adapter(http).similar(_film)), isA<Validation>());
    });

    test('the recorded 500 of an unknown collection and person', () async {
      final http = FakeSeerr()
        ..set(
          'GET api/v1/collection/99999999',
          answered(500, fixture('collection_missing')),
        )
        ..set(
          'GET api/v1/person/99999999',
          answered(500, fixture('person_missing')),
        );
      final adapter = _adapter(http);

      expect(failureOf(await adapter.collection(99999999)), isA<ServerError>());
      expect(failureOf(await adapter.person(99999999)), isA<ServerError>());
    });

    test('an answer that is not an object is malformed', () async {
      final http = FakeSeerr()
        ..set('GET api/v1/collection/263', ok('[]'))
        ..set('GET api/v1/person/525', ok(_unreadable.replaceAll('{', '[')));

      expect(
        failureOf(await _adapter(http).collection(263)),
        isA<MalformedResponse>(),
      );
      expect(
        failureOf(await _adapter(http).person(525)),
        isA<MalformedResponse>(),
      );
    });
  });

  group('the hide settings of the server', () {
    test('Seerr 3.5.2 sends all three, turned on in the recording', () async {
      final http = FakeSeerr()
        ..set(
          'GET api/v1/settings/public',
          ok(fixture('settings_public_hiding')),
        );

      final rules = valueOf(await _adapter(http).hiding());

      expect(rules.available, isTrue);
      expect(rules.requested, isTrue);
      expect(rules.blocklisted, isTrue);
      expect(http.reads('settings/public'), hasLength(1));
      expect(http.writes, isEmpty);
    });

    test('Seerr 3.5.2 with all three off hides nothing', () async {
      final http = FakeSeerr();

      final rules = valueOf(await _adapter(http).hiding());

      expect(rules.any, isFalse);
    });

    test('Jellyseerr 2.7.3 calls the third one hideBlacklisted and has no hideRequested', () async {
      final http = FakeSeerr(product: Product.jellyseerr)
        ..set(
          'GET api/v1/settings/public',
          ok(fixture('settings_public_hiding', Product.jellyseerr)),
        );

      final rules = valueOf(await _adapter(http).hiding());

      expect(rules.available, isTrue);
      expect(rules.blocklisted, isTrue);
      expect(rules.requested, isFalse);
    });

    test('an Overseerr 1.35.0 answer is read from an edited copy: only hideAvailable exists', () async {
      final edited = {...recorded('settings_public_hiding', Product.jellyseerr)}
        ..remove('hideBlacklisted');
      final http = FakeSeerr(product: Product.overseerr)
        ..set('GET api/v1/settings/public', json(edited));

      final rules = valueOf(await _adapter(http).hiding());

      expect(rules.available, isTrue);
      expect(rules.blocklisted, isFalse);
      expect(rules.requested, isFalse);
    });

    test('a settings answer that is not an object is malformed', () async {
      final http = FakeSeerr()..set('GET api/v1/settings/public', ok('[]'));

      expect(
        failureOf(await _adapter(http).hiding()),
        isA<MalformedResponse>(),
      );
    });

    group(
      'which titles a rule hides, on titles of the recorded collection',
      () {
        late List<DiscoveryTitle> parts;

        setUp(() async {
          final http = FakeSeerr()
            ..set('GET api/v1/collection/263', ok(fixture('collection')));
          parts = valueOf(await _adapter(http).collection(263)).parts;
        });

        test('hasActiveRequest is read from the recording', () {
          expect(parts.map((part) => part.hasActiveRequest), [
            true,
            true,
            false,
          ]);
        });

        test('requested hides what has an active request only', () {
          const rules = HideRules(requested: true);

          expect(parts.map(rules.hides), [true, true, false]);
        });

        test('blocklisted hides what the server blocks only', () {
          const rules = HideRules(blocklisted: true);

          expect(parts.map(rules.hides), [false, false, true]);
        });

        test('available hides nothing while no part is available', () {
          const rules = HideRules(available: true);

          expect(parts.map(rules.hides), [false, false, false]);
        });

        test('no rule hides nothing', () {
          const rules = HideRules();

          expect(parts.map(rules.hides), [false, false, false]);
          expect(rules.any, isFalse);
        });
      },
    );

    test('available hides an available and a partly available title', () {
      DiscoveryTitle of(Availability availability) => DiscoveryTitle(
        tmdbId: 1,
        mediaType: DiscoveryMediaType.movie,
        title: 'A title',
        availability: availability,
        availability4k: Availability.unknown,
      );
      const rules = HideRules(available: true);

      expect(rules.hides(of(Availability.available)), isTrue);
      expect(rules.hides(of(Availability.partial)), isTrue);
      expect(rules.hides(of(Availability.processing)), isFalse);
      expect(rules.hides(of(Availability.pending)), isFalse);
      expect(rules.hides(of(Availability.unknown)), isFalse);
    });
  });
}
