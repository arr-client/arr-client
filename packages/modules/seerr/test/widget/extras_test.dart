import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/src/screens/title_line.dart';
import 'package:seerr/src/screens/title_rails.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _movie = 'seerr/titles/movie/155';
const _show = 'seerr/titles/series/1396';

Map<String, Object?> _object(Object? value) => value! as Map<String, Object?>;

List<Object?> _list(Object? value) => value! as List<Object?>;

String _directorName() {
  final credits = _object(recorded('movie_credits')['credits']);
  return _object(
        _list(credits['crew'])
            .firstWhere((m) => _object(m)['job'] == 'Director'),
      )['name']!
      as String;
}

String _collectionName() =>
    _object(recorded('movie_credits')['collection'])['name']! as String;

String _firstActor() =>
    _object(
          _list(_object(recorded('movie_credits')['credits'])['cast']).first,
        )['name']!
        as String;

String _firstCharacter() =>
    _object(
          _list(_object(recorded('movie_credits')['credits'])['cast']).first,
        )['character']!
        as String;

HeldServer _server({String settings = 'settings_public'}) => HeldServer()
  ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
  ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
  ..set('GET api/v1/settings/public', ok(fixture(settings)))
  ..set('GET api/v1/movie/155', ok(fixture('movie_credits')))
  ..set('GET api/v1/tv/1396', ok(fixture('tv_credits')))
  ..set('GET api/v1/movie/155/similar', ok(fixture('similar_movie')))
  ..set(
    'GET api/v1/movie/155/recommendations',
    ok(fixture('recommendations_movie')),
  )
  ..set('GET api/v1/tv/1396/similar', ok(fixture('similar_tv')))
  ..set('GET api/v1/collection/263', ok(fixture('collection')))
  ..set('GET api/v1/person/525', ok(fixture('person')))
  ..set(
    'GET api/v1/person/525/combined_credits',
    ok(fixture('person_credits')),
  );

Future<GoRouter> _open(
  WidgetTester tester,
  FakeSeerr server, {
  String at = 'seerr/discover',
  Size size = const Size(400, 8000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
}) => openSeerr(
  tester,
  server,
  at: at,
  size: size,
  textScale: textScale,
  brightness: brightness,
  trueBlack: trueBlack,
);

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await settle(tester);
  await tapOn(tester, finder);
}

Finder _poster(String title) => find.byWidgetPredicate(
  (widget) => widget is PosterCard && widget.title == title,
);

Answer _unknownRoute() => answered(404, fixture('unknown_route'));

void main() {
  group('the title page', () {
    testWidgets('names the director and the cast, and links the collection', (
      tester,
    ) async {
      await _open(tester, _server(), at: _movie);

      expect(find.text('Directed by'), findsOneWidget);
      expect(find.widgetWithText(TextButton, _directorName()), findsOneWidget);
      expect(find.text('Cast'), findsOneWidget);
      expect(find.text('Part of ${_collectionName()}'), findsOneWidget);
      expect(find.text('More like this'), findsOneWidget);
      expect(find.text('Recommended'), findsOneWidget);
    });

    testWidgets('shows the cast with the role of each without opening it', (
      tester,
    ) async {
      await _open(tester, _server(), at: _movie);

      expect(find.text(_firstActor()), findsOneWidget);
      expect(find.text('as ${_firstCharacter()}'), findsOneWidget);
    });

    testWidgets('reads both rails on its own and offers no text list', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server, at: _movie);
      final wire = results('similar_movie');

      expect(server.reads('movie/155/similar'), hasLength(1));
      expect(server.reads('movie/155/recommendations'), hasLength(1));
      expect(server.reads('movie/155/similar').single.query, {
        'page': ['1'],
      });
      expect(_poster(wire.first['title']! as String), findsOneWidget);
      expect(find.byType(TitleLine), findsNothing);
      expect(find.byType(ExpansionTile), findsNothing);
      expect(find.text('Show more'), findsNothing);
      expect(server.writes, isEmpty);
    });

    testWidgets('reads the next page when the rail is scrolled to its end', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server, at: _movie);
      expect(server.reads('movie/155/similar'), hasLength(1));
      final rail = tester.getCenter(
        _poster(results('similar_movie').first['title']! as String),
      );

      for (
        var step = 0;
        step < 20 && server.reads('movie/155/similar').length < 2;
        step++
      ) {
        await tester.dragFrom(rail, const Offset(-600, 0));
        await settle(tester);
      }

      expect(server.reads('movie/155/similar').last.query, {
        'page': ['2'],
      });
    });

    testWidgets('a poster opens that title page', (tester) async {
      final router = await _open(tester, _server(), at: _movie);
      final first = results('similar_movie').first;

      await tapOn(tester, _poster(first['title']! as String));

      expect(
        router.state.uri.path,
        '/instances/i1/seerr/titles/movie/${first['id']}',
      );
    });

    testWidgets('a cast photo opens the person page', (tester) async {
      final router = await _open(tester, _server(), at: _movie);

      await tapOn(tester, find.text(_firstActor()));

      expect(router.state.uri.path, startsWith('/instances/i1/seerr/people/'));
    });

    testWidgets('See all lists the whole cast', (tester) async {
      await _open(tester, _server(), at: _movie);

      await tapOn(tester, find.text('See all'));

      expect(find.byType(CastListScreen), findsOneWidget);
      expect(find.text(_firstActor()), findsOneWidget);
      expect(find.text('as ${_firstCharacter()}'), findsOneWidget);
    });

    testWidgets('names the creators of a series and offers no collection', (
      tester,
    ) async {
      await _open(tester, _server(), at: _show);

      expect(find.text('Created by'), findsOneWidget);
      expect(find.textContaining('Part of'), findsNothing);
      expect(find.text('Directed by'), findsNothing);
    });

    testWidgets('says a server without the list does not offer it', (
      tester,
    ) async {
      final server = _server()
        ..set('GET api/v1/movie/155/similar', _unknownRoute());
      await _open(tester, server, at: _movie);

      expect(
        find.text(
          'This server does not offer this list. It may be an older version.',
        ),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('says so for a 400 and does not leave a blank rail', (
      tester,
    ) async {
      final server = _server()
        ..set(
          'GET api/v1/movie/155/similar',
          answered(400, '{"message":"Unknown query parameter"}'),
        );
      await _open(tester, server, at: _movie);

      expect(
        find.text(
          'This server does not offer this list. It may be an older version.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('offers a retry after a server error and then shows the rail', (
      tester,
    ) async {
      final server = _server()
        ..set('GET api/v1/movie/155/similar', answered(500, '{"message":"x"}'));
      await _open(tester, server, at: _movie);
      expect(find.text('Retry'), findsOneWidget);
      expect(
        find.textContaining('More like this could not be read.'),
        findsOneWidget,
      );
      server.set('GET api/v1/movie/155/similar', ok(fixture('similar_movie')));

      await tapOn(tester, find.text('Retry'));

      expect(
        _poster(results('similar_movie').first['title']! as String),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('keeps the page when a part of it fails', (tester) async {
      final server = _server()
        ..set('GET api/v1/movie/155/similar', answered(500, '{"message":"x"}'));
      await _open(tester, server, at: _movie);

      expect(find.text('Directed by'), findsOneWidget);
      expect(find.text('Cast'), findsOneWidget);
      expect(find.text('Recommended'), findsOneWidget);
    });
  });

  group('the collection page', () {
    testWidgets('opens from the movie and marks each part by state', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server, at: _movie);

      await tapOn(tester, find.text('Part of ${_collectionName()}'));

      final wire = recorded('collection');
      for (final part in _list(wire['parts'])) {
        expect(find.text(_object(part)['title']! as String), findsOneWidget);
      }
      expect(find.text('Approved'), findsNWidgets(2));
      expect(find.text('Blocklisted'), findsOneWidget);
      expect(find.text('Parts of the collection'), findsOneWidget);
      expect(server.reads('collection/263'), hasLength(1));
      expect(server.writes, isEmpty);
    });

    testWidgets('opens a part as a title page', (tester) async {
      final server = _server()
        ..set('GET api/v1/movie/272', ok(fixture('movie_requested')));
      await _open(tester, server, at: 'seerr/collections/263');
      final first = _object(_list(recorded('collection')['parts']).first);

      await tapOn(tester, find.text(first['title']! as String));

      expect(server.reads('movie/272'), isNotEmpty);
    });

    testWidgets('says a server without collections does not offer them', (
      tester,
    ) async {
      final server = _server()
        ..set('GET api/v1/collection/263', _unknownRoute());

      await _open(tester, server, at: 'seerr/collections/263');

      expect(
        find.text(
          'This server does not offer this page. It may be an older version.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows the failure of a server error with a retry', (
      tester,
    ) async {
      final server = _server()
        ..set(
          'GET api/v1/collection/263',
          answered(500, fixture('collection_missing')),
        );

      await _open(tester, server, at: 'seerr/collections/263');

      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('does not open a collection that is not a number', (
      tester,
    ) async {
      await _open(tester, _server(), at: 'seerr/collections/abc');

      expect(find.text('Parts of the collection'), findsNothing);
    });
  });

  group('the person page', () {
    testWidgets('opens from the director with the titles of the person', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server, at: _movie);

      await tapOn(tester, find.widgetWithText(TextButton, _directorName()));

      final wire = recorded('person');
      expect(find.text(wire['name']! as String), findsWidgets);
      expect(find.text('Acting'), findsOneWidget);
      expect(find.text(wire['biography']! as String), findsOneWidget);
      expect(find.text('Biography'), findsOneWidget);
      expect(find.textContaining('Born '), findsOneWidget);
      expect(server.reads('person/525'), hasLength(1));
      expect(server.reads('person/525/combined_credits'), hasLength(1));
      expect(server.writes, isEmpty);
    });

    testWidgets('lists the crew work after the acting and marks the state', (
      tester,
    ) async {
      await _open(
        tester,
        _server(),
        at: 'seerr/people/525',
        size: const Size(400, 16000),
      );

      expect(find.text('Behind the camera'), findsOneWidget);
      expect(find.text('Blocklisted'), findsNothing);
      await tapOn(tester, find.text('See all').last);
      expect(find.text('Blocklisted'), findsWidgets);
    });

    testWidgets('says a server without people does not offer them', (
      tester,
    ) async {
      final server = _server()
        ..set('GET api/v1/person/525', _unknownRoute())
        ..set('GET api/v1/person/525/combined_credits', _unknownRoute());

      await _open(tester, server, at: 'seerr/people/525');

      expect(
        find.text(
          'This server does not offer this page. It may be an older version.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('keeps the person when only the titles fail, and retries', (
      tester,
    ) async {
      final server = _server()
        ..set(
          'GET api/v1/person/525/combined_credits',
          answered(500, '{"message":"x"}'),
        );
      await _open(tester, server, at: 'seerr/people/525');

      expect(find.text(recorded('person')['name']! as String), findsWidgets);
      expect(find.text('Biography'), findsOneWidget);
      expect(find.text('Acting'), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      server.set(
        'GET api/v1/person/525/combined_credits',
        ok(fixture('person_credits')),
      );

      await tapOn(tester, find.text('Retry'));

      expect(find.text('Acting'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('names a person without titles', (tester) async {
      final server = _server()
        ..set(
          'GET api/v1/person/525/combined_credits',
          json({'cast': <Object?>[], 'crew': <Object?>[], 'id': 525}),
        );

      await _open(tester, server, at: 'seerr/people/525');

      expect(
        find.text('The server lists no titles for this person.'),
        findsOneWidget,
      );
    });
  });

  group('the hide switch of Discover', () {
    Map<String, Object?> editedPage() {
      final page = recorded('discover_movies');
      final all = results('discover_movies');
      Map<String, Object?> media(int status, {bool active = false}) => {
        'id': 1,
        'mediaType': 'movie',
        'status': status,
        'status4k': 1,
        'hasActiveRequest': active,
      };
      return {
        ...page,
        'results': [
          {...all[0], 'mediaInfo': media(5)},
          {...all[1], 'mediaInfo': media(6)},
          {...all[2], 'mediaInfo': media(3, active: true)},
          {...all[0], 'id': 999001, 'title': 'An unmarked movie'},
        ],
      };
    }

    HeldServer hidingServer({String settings = 'settings_public_hiding'}) {
      final page = editedPage();
      final server = _server(settings: settings)
        ..set('GET api/v1/discover/trending', json(page));
      for (final result in _list(page['results']).take(3)) {
        final wire = _object(result);
        server.set('GET api/v1/movie/${wire['id']}', json(wire));
      }
      return server;
    }

    String name(int index) => index == 3
        ? 'An unmarked movie'
        : results('discover_movies')[index]['title']! as String;

    testWidgets('starts on where the server hides, on an edited copy', (
      tester,
    ) async {
      await _open(tester, hidingServer());

      expect(find.text('Hide what is available or requested'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      expect(
        find.text(
          "This server's settings hide available, requested, blocklisted titles.",
        ),
        findsOneWidget,
      );
      expect(find.text('3 titles are hidden.'), findsOneWidget);
      expect(find.text(name(0)), findsNothing);
      expect(find.text(name(1)), findsNothing);
      expect(find.text(name(2)), findsNothing);
      expect(find.text(name(3)), findsOneWidget);
    });

    testWidgets('shows everything again when the switch is turned off', (
      tester,
    ) async {
      await _open(tester, hidingServer());

      await tapOn(tester, find.byType(Switch));

      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(find.text(name(0)), findsOneWidget);
      expect(find.text(name(1)), findsOneWidget);
      expect(find.text(name(2)), findsOneWidget);
      expect(find.textContaining('hidden.'), findsNothing);
      expect(find.text('Blocklisted'), findsOneWidget);
    });

    testWidgets('keeps the choice when another list is opened', (tester) async {
      final server = hidingServer()
        ..set('GET api/v1/discover/movies', json(editedPage()));
      await _open(tester, server);
      await tapOn(tester, find.byType(Switch));

      await tapOn(tester, find.text('Popular movies'));

      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(find.text(name(0)), findsOneWidget);
    });

    testWidgets('offers no switch where the server hides nothing', (
      tester,
    ) async {
      await _open(tester, hidingServer(settings: 'settings_public'));

      expect(find.byType(Switch), findsNothing);
      expect(find.text(name(0)), findsOneWidget);
      expect(find.text(name(1)), findsOneWidget);
    });

    testWidgets(
      'offers no switch for a Jellyseerr answer without a rule it has',
      (tester) async {
        final server = hidingServer(settings: 'settings_public');
        final none = {
          ...recorded('settings_public_hiding', Product.jellyseerr),
          'hideAvailable': false,
          'hideBlacklisted': false,
        };
        server.set('GET api/v1/settings/public', json(none));

        await _open(tester, server);

        expect(find.byType(Switch), findsNothing);
      },
    );

    testWidgets(
      'reads the Jellyseerr name of the blocklist, on a recorded answer',
      (tester) async {
        final server = hidingServer(settings: 'settings_public');
        server.set(
          'GET api/v1/settings/public',
          ok(fixture('settings_public_hiding', Product.jellyseerr)),
        );

        await _open(tester, server);

        expect(
          find.text(
            "This server's settings hide available, blocklisted titles.",
          ),
          findsOneWidget,
        );
        expect(find.text(name(1)), findsNothing);
        expect(find.text(name(2)), findsOneWidget);
      },
    );

    testWidgets(
      'shows everything and no switch when the rules cannot be read',
      (tester) async {
        final server = hidingServer()
          ..set('GET api/v1/settings/public', answered(500, '{"message":"x"}'));

        await _open(tester, server);

        expect(find.byType(Switch), findsNothing);
        expect(find.text(name(0)), findsOneWidget);
      },
    );

    testWidgets('does not hide the results of a search, on an edited copy', (
      tester,
    ) async {
      final found = results('search').first;
      final marked = {
        ...found,
        'mediaInfo': {
          'id': 1,
          'mediaType': 'movie',
          'status': 5,
          'status4k': 1,
        },
      };
      final server = hidingServer()
        ..set(
          'GET api/v1/search',
          json({
            ...recorded('search'),
            'results': [marked],
          }),
        )
        ..set('GET api/v1/movie/${found['id']}', json(marked));
      await _open(tester, server);

      await tester.enterText(find.byType(TextField), 'night');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);

      expect(find.byType(Switch), findsNothing);
      expect(find.textContaining('hidden.'), findsNothing);
      expect(find.text(found['title']! as String), findsOneWidget);
    });

    testWidgets('says so when the switch hides every title of a list', (
      tester,
    ) async {
      final page = recorded('discover_movies');
      final all = [
        for (final result in results('discover_movies'))
          {
            ...result,
            'mediaInfo': {
              'id': 1,
              'mediaType': 'movie',
              'status': 5,
              'status4k': 1,
            },
          },
      ];
      final server = hidingServer()
        ..set(
          'GET api/v1/discover/trending',
          json({...page, 'results': all, 'totalPages': 1}),
        );
      for (final result in all) {
        server.set('GET api/v1/movie/${result['id']}', json(result));
      }

      await _open(tester, server);

      expect(
        find.text('Every title of this list is hidden by the switch above.'),
        findsOneWidget,
      );
    });

    testWidgets('offers no Browse trending where the switch hides all', (
      tester,
    ) async {
      final page = recorded('discover_movies');
      final all = [
        for (final result in results('discover_movies'))
          {
            ...result,
            'mediaInfo': {
              'id': 1,
              'mediaType': 'movie',
              'status': 5,
              'status4k': 1,
            },
          },
      ];
      final server = hidingServer()
        ..set(
          'GET api/v1/discover/movies',
          json({...page, 'results': all, 'totalPages': 1}),
        );
      for (final result in all) {
        server.set('GET api/v1/movie/${result['id']}', json(result));
      }

      await _open(tester, server);
      await _tapVisible(tester, find.text('Popular movies'));

      expect(
        find.text('Every title of this list is hidden by the switch above.'),
        findsOneWidget,
      );
      expect(find.text('Browse trending'), findsNothing);
    });
  });

  group('on a narrow screen with large text', () {
    for (final (brightness, trueBlack) in [
      (Brightness.light, false),
      (Brightness.dark, false),
      (Brightness.dark, true),
    ]) {
      for (final scale in [2.0, 3.0]) {
        testWidgets('fits, $brightness, true black $trueBlack, at $scale', (
          tester,
        ) async {
          final router = await _open(
            tester,
            _server(),
            at: _movie,
            size: const Size(320, 6000),
            textScale: scale,
            brightness: brightness,
            trueBlack: trueBlack,
          );
          expect(tester.takeException(), isNull);
          expectTextFits(find.text('Part of ${_collectionName()}'));
          expectTextFits(find.text(_directorName()));
          expect(tester.takeException(), isNull);
          expectTextFits(find.text('as ${_firstCharacter()}'));

          unawaited(router.push('/instances/i1/seerr/collections/263'));
          await settle(tester);
          expect(tester.takeException(), isNull);
          expectTextFits(find.text('Approved').first);

          unawaited(router.push('/instances/i1/seerr/people/525'));
          await settle(tester);
          expect(tester.takeException(), isNull);
          expectTextFits(find.text('Acting'));
        });
      }
    }

    testWidgets('fits the hide switch at 320 dp and 300% text', (tester) async {
      final page = recorded('discover_movies');
      final server = _server(settings: 'settings_public_hiding')
        ..set('GET api/v1/discover/trending', json(page));

      await _open(tester, server, size: const Size(320, 800), textScale: 3);

      expect(tester.takeException(), isNull);
      expectTextFits(find.text('Hide what is available or requested'));
      expect(
        tester.getSize(find.byType(SwitchListTile)).height,
        greaterThanOrEqualTo(48),
      );
    });

    testWidgets('fits the shelf failure at 320 dp and 300% text', (
      tester,
    ) async {
      final server = _server()
        ..set('GET api/v1/movie/155/similar', _unknownRoute());
      await _open(
        tester,
        server,
        at: _movie,
        size: const Size(320, 14000),
        textScale: 3,
      );

      expect(tester.takeException(), isNull);
      expectTextFits(
        find.text(
          'This server does not offer this list. It may be an older version.',
        ),
      );
    });
  });
}
