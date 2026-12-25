import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/src/screens/title_facts.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';

import '../contract/support.dart';
import 'support.dart';

const _empty = {'page': 1, 'totalPages': 1, 'results': <Object?>[]};

List<Map<String, Object?>> _genres(String name, [Product? product]) => [
  for (final entry
      in jsonDecode(fixture(name, product ?? Product.seerr)) as List<Object?>)
    entry! as Map<String, Object?>,
];

HeldServer _server({
  Map<String, Object?>? movieGenre,
  Map<String, Object?>? tvGenre,
  Map<String, Object?>? studio,
  Map<String, Object?>? network,
  bool hiding = false,
}) {
  final server = HeldServer()
    ..set('GET api/v1/auth/me', ok(fixture('auth_me_member')))
    ..set('GET api/v1/user/2/quota', ok(fixture('quota_used')))
    ..set('GET api/v1/discover/trending', json(_empty))
    ..set('GET api/v1/discover/movies', json(_empty))
    ..set('GET api/v1/genres/movie', ok(fixture('genres_movie')))
    ..set('GET api/v1/genres/tv', ok(fixture('genres_tv')))
    ..set('GET api/v1/movie/155', ok(fixture('movie_credits')))
    ..set('GET api/v1/tv/1396', ok(fixture('tv_credits')));
  if (hiding) {
    server.set(
      'GET api/v1/settings/public',
      ok(fixture('settings_public_hiding')),
    );
  }
  final movies = _genres('genres_movie');
  final series = _genres('genres_tv');
  server
    ..set(
      'GET api/v1/discover/movies/genre/${movies.first['id']}',
      json(movieGenre ?? recorded('discover_movies_genre')),
    )
    ..set(
      'GET api/v1/discover/tv/genre/${series.first['id']}',
      json(tvGenre ?? recorded('discover_tv_genre')),
    )
    ..set(
      'GET api/v1/discover/movies/studio/174',
      json(studio ?? recorded('discover_movies_studio')),
    )
    ..set(
      'GET api/v1/discover/tv/network/174',
      json(network ?? recorded('discover_tv_network')),
    );
  return server;
}

String _title(Map<String, Object?> page, int index) =>
    ((page['results']! as List<Object?>)[index]!
            as Map<String, Object?>)['title']!
        as String;

String _show(Map<String, Object?> page, int index) =>
    ((page['results']! as List<Object?>)[index]!
            as Map<String, Object?>)['name']!
        as String;

Future<GoRouter> _open(
  WidgetTester tester,
  HeldServer server, {
  String at = 'seerr/discover',
  Size size = const Size(400, 3000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  bool followsPlatform = false,
  RecordingArtwork? artwork,
}) => openSeerr(
  tester,
  server,
  at: at,
  size: size,
  textScale: textScale,
  brightness: brightness,
  trueBlack: trueBlack,
  followsPlatform: followsPlatform,
  artwork: artwork,
);

Future<void> _openGenres(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Genres'));
  await tapOn(tester, find.widgetWithText(FilterChip, 'Genres'));
}

Future<void> _pick(WidgetTester tester, Finder chip) async {
  await tester.ensureVisible(chip);
  await tapOn(tester, chip);
}

Finder _genre(String name) => find.widgetWithText(ChoiceChip, name);

void main() {
  final movieGenres = _genres('genres_movie');
  final tvGenres = _genres('genres_tv');
  final firstMovie = movieGenres.first['name']! as String;
  final firstSeries = tvGenres.first['name']! as String;

  group('the genre chips on Discover', () {
    testWidgets('read nothing until the chip is opened', (tester) async {
      final server = _server();
      await _open(tester, server);

      expect(server.reads('genres/movie'), isEmpty);
      expect(server.reads('genres/tv'), isEmpty);
      expect(find.text('Movie genres'), findsNothing);
      expect(find.widgetWithText(FilterChip, 'Genres'), findsOneWidget);
    });

    testWidgets('read each list once, the films first, and show both', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server);
      await _openGenres(tester);

      final paths = [
        for (final request in server.requests)
          if (request.path.startsWith('api/v1/genres/')) request.path,
      ];
      expect(paths, ['api/v1/genres/movie', 'api/v1/genres/tv']);
      expect(find.text('Movie genres'), findsOneWidget);
      expect(find.text('Series genres'), findsOneWidget);
      for (final genre in [...movieGenres, ...tvGenres]) {
        expect(_genre(genre['name']! as String), findsWidgets);
      }
      await tapOn(tester, find.widgetWithText(FilterChip, 'Genres'));
      await _openGenres(tester);
      expect(server.reads('genres/movie'), hasLength(1));
      expect(server.reads('genres/tv'), hasLength(1));
      expect(server.writes, isEmpty);
    });

    testWidgets('choosing one lists its titles with page one and says which', (
      tester,
    ) async {
      final page = recorded('discover_movies_genre');
      final server = _server(movieGenre: page);
      await _open(tester, server);
      await _openGenres(tester);
      await _pick(tester, _genre(firstMovie).first);

      final path = 'discover/movies/genre/${movieGenres.first['id']}';
      expect(server.reads(path).single.query, {
        'page': ['1'],
      });
      expect(find.text(_title(page, 0)), findsOneWidget);
      expect(find.text('Genre: $firstMovie'), findsOneWidget);
      expect(
        tester.widget<ChoiceChip>(_genre(firstMovie).first).selected,
        isTrue,
      );
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Trending'))
            .selected,
        isFalse,
      );
    });

    testWidgets('choosing a series genre lists series', (tester) async {
      final page = recorded('discover_tv_genre');
      final server = _server(tvGenre: page);
      await _open(tester, server);
      await _openGenres(tester);
      await _pick(tester, _genre(firstSeries).last);

      expect(
        server.reads('discover/tv/genre/${tvGenres.first['id']}'),
        hasLength(1),
      );
      expect(find.text(_show(page, 0)), findsOneWidget);
    });

    testWidgets('clear the search term', (tester) async {
      final server = _server();
      await _open(tester, server);
      await tester.enterText(find.byType(TextField), 'anything');
      await _openGenres(tester);
      await _pick(tester, _genre(firstMovie).first);

      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    });

    testWidgets('Show more reads the next page, one request at a time', (
      tester,
    ) async {
      final page = recorded('discover_movies_genre');
      final server = _server(movieGenre: page);
      await _open(tester, server);
      await _openGenres(tester);
      await _pick(tester, _genre(firstMovie).first);

      final path = 'discover/movies/genre/${movieGenres.first['id']}';
      await tester.dragUntilVisible(
        find.text('Show more'),
        find.byType(ListView).last,
        const Offset(0, -400),
      );
      await tapOn(tester, find.text('Show more'));

      final queries = [for (final read in server.reads(path)) read.query];
      expect(queries, [
        {
          'page': ['1'],
        },
        {
          'page': ['2'],
        },
      ]);
    });

    testWidgets('keep the choice when refreshed', (tester) async {
      final server = _server();
      await _open(tester, server);
      await _openGenres(tester);
      await _pick(tester, _genre(firstMovie).first);
      await tapOn(tester, find.byTooltip('Refresh'));

      final path = 'discover/movies/genre/${movieGenres.first['id']}';
      expect(server.reads(path), hasLength(2));
      expect(find.text('Genre: $firstMovie'), findsOneWidget);
    });

    testWidgets('the selected chip returns to the usual lists', (tester) async {
      final server = _server();
      await _open(tester, server);
      await _openGenres(tester);
      await _pick(tester, _genre(firstMovie).first);
      await tapOn(tester, find.byTooltip('Back to the usual lists'));

      expect(find.text('Genre: $firstMovie'), findsNothing);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Trending'))
            .selected,
        isTrue,
      );
    });

    testWidgets('a category chosen after a genre lists the category', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server);
      await _openGenres(tester);
      await _pick(tester, _genre(firstMovie).first);
      await tester.ensureVisible(find.text('Popular movies'));
      await tapOn(tester, find.text('Popular movies'));

      expect(server.reads('discover/movies'), hasLength(1));
      expect(find.text('Genre: $firstMovie'), findsNothing);
    });

    testWidgets('keep the hide switch on a genre list', (tester) async {
      final server = _server(hiding: true);
      await _open(tester, server);
      await _openGenres(tester);
      await _pick(tester, _genre(firstMovie).first);

      expect(find.text('Hide what is available or requested'), findsOneWidget);
      expect(find.byType(SwitchListTile), findsOneWidget);
    });

    testWidgets('show the request state of a listed title', (tester) async {
      final page = recorded('discover_movies_genre');
      final results = [...(page['results']! as List<Object?>)];
      final first = {
        ...(results.first! as Map<String, Object?>),
        'mediaInfo': {
          'id': 9,
          'status': 2,
          'requests': [
            {'id': 1, 'status': 1, 'is4k': false},
          ],
        },
      };
      results[0] = first;
      final edited = {...page, 'results': results};
      final server = _server(movieGenre: edited)
        ..set('GET api/v1/movie/${first['id']}', json(first));
      await _open(tester, server);
      await _openGenres(tester);
      await _pick(tester, _genre(firstMovie).first);

      expect(find.text('Waiting for approval'), findsWidgets);
      expect(find.byIcon(Icons.schedule), findsWidgets);
    });

    testWidgets('only build the rows near the screen', (tester) async {
      final page = recorded('discover_movies_genre');
      final base =
          (page['results']! as List<Object?>).first! as Map<String, Object?>;
      final many = {
        ...page,
        'results': [
          for (var i = 0; i < 80; i++)
            {...base, 'id': 9000 + i, 'title': 'Facet title $i'},
        ],
      };
      final server = _server(movieGenre: many);
      await _open(tester, server, size: const Size(400, 700));
      await _openGenres(tester);
      await _pick(tester, _genre(firstMovie).first);

      expect(find.text('Facet title 0'), findsOneWidget);
      expect(find.text('Facet title 79', skipOffstage: false), findsNothing);
      expect(
        find
            .textContaining('Facet title', skipOffstage: false)
            .evaluate()
            .length,
        lessThan(40),
      );
    });
  });

  group('when the genres or a list cannot be read', () {
    testWidgets('a failed genre list says so with Retry and keeps the lists', (
      tester,
    ) async {
      final server = _server()
        ..set('GET api/v1/genres/movie', answered(500, '{"message":"x"}'));
      await _open(tester, server);
      await _openGenres(tester);

      expect(
        find.textContaining('The genres could not be read'),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Series genres'), findsOneWidget);
      expect(_genre(firstSeries), findsWidgets);
      expect(find.widgetWithText(ChoiceChip, 'Trending'), findsOneWidget);
      await tester.ensureVisible(find.text('Popular movies'));
      await tapOn(tester, find.text('Popular movies'));
      expect(server.reads('discover/movies'), hasLength(1));
    });

    testWidgets('Retry reads the genres again', (tester) async {
      final server = _server()
        ..set('GET api/v1/genres/movie', answered(500, '{"message":"x"}'));
      await _open(tester, server);
      await _openGenres(tester);
      server.set('GET api/v1/genres/movie', ok(fixture('genres_movie')));
      await tapOn(tester, find.text('Retry'));

      expect(find.textContaining('The genres could not be read'), findsNothing);
      expect(_genre(firstMovie), findsWidgets);
      expect(server.reads('genres/movie'), hasLength(2));
    });

    testWidgets('a server without the genres route says it does not offer it', (
      tester,
    ) async {
      final server = _server()
        ..set('GET api/v1/genres/tv', answered(404, '{"message":"no"}'));
      await _open(tester, server);
      await _openGenres(tester);

      expect(
        find.text(
          'This server does not offer this list. It may be an older version.',
        ),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('a list the server answers 404 says it does not offer it', (
      tester,
    ) async {
      final server = _server()
        ..set(
          'GET api/v1/discover/movies/genre/${movieGenres.first['id']}',
          answered(404, '{"message":"no"}'),
        );
      await _open(tester, server);
      await _openGenres(tester);
      await _pick(tester, _genre(firstMovie).first);

      expect(
        find.text(
          'This server does not offer this list. It may be an older version.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(ChoiceChip, 'Trending'), findsOneWidget);
    });

    testWidgets('a list the server answers 400 says it does not offer it', (
      tester,
    ) async {
      final server = _server()
        ..set(
          'GET api/v1/discover/movies/genre/${movieGenres.first['id']}',
          answered(400, '{"message":"no"}'),
        );
      await _open(tester, server);
      await _openGenres(tester);
      await _pick(tester, _genre(firstMovie).first);

      expect(find.textContaining('does not offer this list'), findsOneWidget);
    });

    testWidgets('a list that fails says so with Retry', (tester) async {
      final server = _server()
        ..set(
          'GET api/v1/discover/movies/genre/${movieGenres.first['id']}',
          answered(500, '{"message":"x"}'),
        );
      await _open(tester, server);
      await _openGenres(tester);
      await _pick(tester, _genre(firstMovie).first);

      expect(find.text('Retry'), findsWidgets);
      expect(find.textContaining('does not offer this list'), findsNothing);
    });

    testWidgets('an empty list says there is nothing', (tester) async {
      final server = _server(movieGenre: _empty);
      await _open(tester, server);
      await _openGenres(tester);
      await _pick(tester, _genre(firstMovie).first);

      expect(find.text('This list is empty.'), findsOneWidget);
      expect(find.text('Genre: $firstMovie'), findsOneWidget);
    });
  });

  group('the chips on a title page', () {
    testWidgets('a genre opens Discover on that genre', (tester) async {
      final wire = recorded('movie_credits');
      final genre =
          (wire['genres']! as List<Object?>).first! as Map<String, Object?>;
      final server = _server()
        ..set(
          'GET api/v1/discover/movies/genre/${genre['id']}',
          json(recorded('discover_movies_genre')),
        );
      await _open(tester, server, at: 'seerr/titles/movie/155');

      await tapOn(
        tester,
        find.widgetWithText(ActionChip, genre['name']! as String),
      );

      expect(
        server.reads('discover/movies/genre/${genre['id']}'),
        hasLength(1),
      );
      expect(find.text('Genre: ${genre['name']}'), findsOneWidget);
      expect(
        find.text(_title(recorded('discover_movies_genre'), 0)),
        findsOneWidget,
      );
    });

    testWidgets('a studio opens the films of that studio', (tester) async {
      final wire = recorded('movie_credits');
      final studio =
          (wire['productionCompanies']! as List<Object?>).first!
              as Map<String, Object?>;
      final server = _server()
        ..set(
          'GET api/v1/discover/movies/studio/${studio['id']}',
          json(recorded('discover_movies_studio')),
        );
      await _open(tester, server, at: 'seerr/titles/movie/155');

      await tapOn(
        tester,
        find.widgetWithText(ActionChip, studio['name']! as String),
      );

      expect(
        server.reads('discover/movies/studio/${studio['id']}'),
        hasLength(1),
      );
      expect(find.text('Studio: ${studio['name']}'), findsOneWidget);
    });

    testWidgets('a network opens the series of that network', (tester) async {
      final wire = recorded('tv_credits');
      final network =
          (wire['networks']! as List<Object?>).first! as Map<String, Object?>;
      final server = _server()
        ..set(
          'GET api/v1/discover/tv/network/${network['id']}',
          json(recorded('discover_tv_network')),
        );
      await _open(tester, server, at: 'seerr/titles/series/1396');

      await tapOn(
        tester,
        find.widgetWithText(ActionChip, network['name']! as String),
      );

      expect(
        server.reads('discover/tv/network/${network['id']}'),
        hasLength(1),
      );
      expect(find.text('Network: ${network['name']}'), findsOneWidget);
    });

    testWidgets('the chips are 48 dp and named for the screen reader', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final wire = recorded('movie_credits');
      final genre =
          (wire['genres']! as List<Object?>).first! as Map<String, Object?>;
      await _open(tester, _server(), at: 'seerr/titles/movie/155');

      final chip = find.widgetWithText(ActionChip, genre['name']! as String);
      expect(tester.getSize(chip).height, greaterThanOrEqualTo(48));
      expect(find.byTooltip('Browse ${genre['name']}'), findsOneWidget);
      expect(find.bySemanticsLabel('Genres'), findsOneWidget);
      expect(find.bySemanticsLabel('Studios'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('going back returns to the title', (tester) async {
      final wire = recorded('movie_credits');
      final genre =
          (wire['genres']! as List<Object?>).first! as Map<String, Object?>;
      final server = _server()
        ..set(
          'GET api/v1/discover/movies/genre/${genre['id']}',
          json(recorded('discover_movies_genre')),
        );
      final router = await _open(tester, server, at: 'seerr/titles/movie/155');
      await tapOn(
        tester,
        find.widgetWithText(ActionChip, genre['name']! as String),
      );
      router.pop();
      await settle(tester);

      expect(find.byType(TitleFactsBlock), findsOneWidget);
    });

    testWidgets(
      'a link that names a studio for a series lists the usual lists',
      (tester) async {
        final server = _server();
        await _open(
          tester,
          server,
          at: 'seerr/discover?type=series&facet=studio&id=3&name=Odd',
        );

        expect(find.text('Studio: Odd'), findsNothing);
        expect(server.reads('discover/trending'), hasLength(1));
      },
    );

    testWidgets('a link that names a category starts on that list', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server, at: 'seerr/discover?category=popularMovies');

      expect(server.reads('discover/movies'), hasLength(1));
      expect(server.reads('discover/trending'), isEmpty);
    });

    testWidgets('a link with a category that does not exist lists trending', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server, at: 'seerr/discover?category=nonsense');

      expect(server.reads('discover/trending'), hasLength(1));
    });

    testWidgets('a link without a name lists the usual lists', (tester) async {
      final server = _server();
      await _open(
        tester,
        server,
        at: 'seerr/discover?type=movie&facet=genre&id=3',
      );

      expect(server.reads('discover/trending'), hasLength(1));
    });
  });

  group('artwork and privacy', () {
    testWidgets('with artwork off a genre list asks for no picture', (
      tester,
    ) async {
      final artwork = RecordingArtwork(on: false);
      final server = _server();
      await _open(tester, server, artwork: artwork);
      await _openGenres(tester);
      await _pick(tester, _genre(firstMovie).first);

      expect(find.byType(Image), findsNothing);
    });

    testWidgets('a name with control characters is shown clean', (
      tester,
    ) async {
      final server = _server()
        ..set(
          'GET api/v1/genres/movie',
          json([
            {'id': movieGenres.first['id'], 'name': 'Dra\u0007ma'},
          ]),
        );
      await _open(tester, server);
      await _openGenres(tester);

      expect(find.textContaining('\u0007'), findsNothing);
    });
  });

  group('at the extremes', () {
    for (final scale in [1.0, 1.25, 1.5, 1.75, 2.0, 2.25, 2.5, 2.75, 3.0]) {
      testWidgets(
        'overflows nowhere at 320 dp and ${(scale * 100).round()}% text',
        (tester) async {
          const long = 'Science Fiction and Fantasy Adventure Specials';
          final server = _server()
            ..set(
              'GET api/v1/genres/movie',
              json([
                {'id': movieGenres.first['id'], 'name': long},
              ]),
            );
          await _open(
            tester,
            server,
            size: const Size(320, 900),
            textScale: scale,
          );
          await _openGenres(tester);
          await _pick(tester, _genre(long).first);

          expect(tester.takeException(), isNull);
          expect(find.byType(FilterChip), findsOneWidget);
          expectChipLabelsFit(['Genre: $long', 'Genres']);
        },
      );

      testWidgets('a long studio fits its chip on the title page at 320 dp and '
          '${(scale * 100).round()}% text', (tester) async {
        const long = 'Warner Bros Pictures International Distribution';
        final wire = recorded('movie_credits');
        final companies = [...(wire['productionCompanies']! as List<Object?>)];
        companies[0] = {
          ...(companies.first! as Map<String, Object?>),
          'name': long,
        };
        final server = _server()
          ..set(
            'GET api/v1/movie/155',
            json({...wire, 'productionCompanies': companies}),
          );
        await _open(
          tester,
          server,
          at: 'seerr/titles/movie/155',
          size: const Size(320, 3000),
          textScale: scale,
        );

        expect(tester.takeException(), isNull);
        final chip = find.widgetWithText(ActionChip, long);
        expect(chip, findsOneWidget);
        expectTextFits(find.descendant(of: chip, matching: find.text(long)));
        expect(tester.getSize(chip).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(chip).width, lessThanOrEqualTo(320));
      });
    }

    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets(
        'is accessible in three themes at ${(scale * 100).round()}% text',
        (tester) async {
          final server = _server();
          await _open(
            tester,
            server,
            size: const Size(320, 640),
            textScale: scale,
            followsPlatform: true,
          );
          await _openGenres(tester);
          await _pick(tester, _genre(firstMovie).first);
          await expectAccessible(tester);
        },
      );
    }

    for (final (label, black) in [('dark', false), ('true black', true)]) {
      testWidgets('is drawn on a truly dark page in $label', (tester) async {
        final server = _server();
        await _open(
          tester,
          server,
          size: const Size(320, 1200),
          brightness: Brightness.dark,
          trueBlack: black,
        );
        await _openGenres(tester);
        final page = Theme.of(tester.element(find.byType(Scaffold).first));
        expect(page.brightness, Brightness.dark);
        final luminance = page.colorScheme.surface.computeLuminance();
        expect(black ? luminance == 0 : luminance < 0.05, isTrue);
      });
    }

    testWidgets('the genre chips are 48 dp tall and the chip row is named', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server(), size: const Size(320, 900));
      await _openGenres(tester);

      final chip = _genre(firstMovie).first;
      expect(tester.getSize(chip).height, greaterThanOrEqualTo(48));
      expect(
        tester.getSemantics(find.text('Movie genres')),
        isSemantics(label: 'Movie genres', isHeader: true),
      );
      handle.dispose();
    });
  });
}
