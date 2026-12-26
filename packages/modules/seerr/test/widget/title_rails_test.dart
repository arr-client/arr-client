import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _movie = 'seerr/titles/movie/155';

typedef _Map = Map<String, Object?>;

class _Loader implements ArtworkLoader {
  _Loader({this.allowed = true});

  bool allowed;

  final asked = <MediaImage>[];

  List<MediaImage> get posters => [
    for (final image in asked)
      if (image.type == MediaImageType.poster) image,
  ];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    if (!allowed) return null;
    asked.add(image);
    return null;
  }
}

FakeSeerr _server({Answer? similar, Answer? recommendations}) {
  final server = FakeSeerr()
    ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
    ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
    ..set('GET api/v1/settings/public', ok(fixture('settings_public')))
    ..set('GET api/v1/movie/155', ok(fixture('movie_credits')))
    ..set(
      'GET api/v1/movie/155/similar',
      similar ?? ok(fixture('similar_movie')),
    )
    ..set(
      'GET api/v1/movie/155/recommendations',
      recommendations ?? ok(fixture('recommendations_movie')),
    );
  return server;
}

Answer _page(List<_Map> results, {int page = 1, int pages = 1}) => json({
  'page': page,
  'totalPages': pages,
  'totalResults': results.length,
  'results': results,
});

_Map _standing(_Map result, {int? status, int? requestStatus}) => {
  ...result,
  'mediaInfo': {
    'id': 1,
    'mediaType': 'movie',
    'status': ?status,
    'status4k': 1,
    'requests': [
      if (requestStatus != null) {'id': 1, 'status': requestStatus},
    ],
  },
};

Future<void> _open(
  WidgetTester tester,
  FakeSeerr server, {
  Size size = const Size(400, 3000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  ArtworkLoader? artwork,
}) async {
  await openSeerr(
    tester,
    server,
    at: _movie,
    size: size,
    textScale: textScale,
    brightness: brightness,
    trueBlack: trueBlack,
    artwork: artwork,
  );
}

Finder _card(String title) => find.byWidgetPredicate(
  (widget) => widget is PosterCard && widget.title == title,
);

String _titleOf(_Map result) => result['title']! as String;

void main() {
  group('the standing chip of a poster', () {
    final base = results('recommendations_movie');
    final cases = <(String, int?, int?, String?, IconData?)>[
      ('available', 5, null, 'Available', Icons.check_circle),
      (
        'partly available',
        4,
        null,
        'Partly available',
        Icons.incomplete_circle,
      ),
      ('processing', 3, null, 'Requested', Icons.hourglass_top),
      ('pending', 2, null, 'Requested', Icons.hourglass_top),
      ('a request waiting', null, 1, 'Requested', Icons.hourglass_top),
      ('a request approved', null, 2, 'Requested', Icons.hourglass_top),
      ('unknown', 1, null, null, null),
    ];
    for (final (name, status, request, word, icon) in cases) {
      testWidgets('$name shows ${word ?? 'no chip'}', (tester) async {
        final marked = _standing(
          base.first,
          status: status,
          requestStatus: request,
        );
        final server = _server(
          recommendations: _page([marked, ...base.skip(1).take(4)]),
        );
        await _open(tester, server);

        final card = _card(_titleOf(base.first)).first;
        if (word == null) {
          expect(
            find.descendant(
              of: card,
              matching: find.byIcon(Icons.check_circle),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: card,
              matching: find.byIcon(Icons.hourglass_top),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: card,
              matching: find.byIcon(Icons.incomplete_circle),
            ),
            findsNothing,
          );
        } else {
          expect(
            find.descendant(of: card, matching: find.text(word)),
            findsOneWidget,
          );
          expect(
            find.descendant(of: card, matching: find.byIcon(icon!)),
            findsOneWidget,
          );
        }
      });
    }

    testWidgets('is spoken with the title, the year and the place', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final marked = _standing(base.first, status: 3);
      final server = _server(
        recommendations: _page([marked, ...base.skip(1).take(4)]),
      );
      await _open(tester, server);

      expect(
        find.bySemanticsLabel(
          RegExp('${_titleOf(base.first)}, Requested, Movie.*, 1 of 5'),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  group('the rails', () {
    testWidgets('are read only as they come near the screen', (tester) async {
      final server = _server();
      await _open(tester, server, size: const Size(400, 400), textScale: 3);

      expect(server.reads('movie/155/similar'), isEmpty);
      expect(server.reads('movie/155/recommendations'), isEmpty);

      await tester.scrollUntilVisible(
        find.text('More like this'),
        50,
        maxScrolls: 200,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(tester);

      expect(server.reads('movie/155/similar'), hasLength(1));
      expect(server.reads('movie/155/recommendations'), isEmpty);

      await tester.scrollUntilVisible(
        find.text('Recommended'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(tester);

      expect(server.reads('movie/155/recommendations'), hasLength(1));
    });

    testWidgets('ask for the pictures of the posters near the screen only', (
      tester,
    ) async {
      final loader = _Loader();
      await _open(tester, _server(), artwork: loader);

      final wanted =
          results('similar_movie').length +
          results('recommendations_movie').length;
      expect(loader.posters, isNotEmpty);
      expect(loader.posters.length, lessThan(wanted ~/ 2));
    });

    testWidgets('ask for no picture at all with artwork off', (tester) async {
      final loader = _Loader(allowed: false);
      final server = _server();
      await _open(tester, server, artwork: loader);

      expect(loader.asked, isEmpty);
      expect(find.byType(PosterCard), findsWidgets);
      expect(find.text(_titleOf(results('similar_movie').first)), findsWidgets);
      for (final request in server.requests) {
        expect(request.path, isNot(contains('imageproxy')));
        expect(request.path, isNot(contains('image.tmdb.org')));
      }
    });

    testWidgets('leave out a rail with nothing in it', (tester) async {
      final server = _server(similar: _page(const []));
      await _open(tester, server);

      expect(find.text('More like this'), findsNothing);
      expect(find.textContaining('Nothing'), findsNothing);
      expect(find.textContaining('lists no titles'), findsNothing);
      expect(find.text('Recommended'), findsOneWidget);
    });

    testWidgets('show a loading placeholder with words while they read', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final server = HeldServer()
        ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
        ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
        ..set('GET api/v1/settings/public', ok(fixture('settings_public')))
        ..set('GET api/v1/movie/155', ok(fixture('movie_credits')))
        ..set('GET api/v1/movie/155/similar', ok(fixture('similar_movie')))
        ..set(
          'GET api/v1/movie/155/recommendations',
          ok(fixture('recommendations_movie')),
        );
      server.held['GET api/v1/movie/155/similar'] = Completer<void>();
      await openSeerr(tester, server, at: _movie, size: const Size(400, 3000));

      expect(find.text('More like this'), findsOneWidget);
      expect(find.bySemanticsLabel('Reading More like this'), findsOneWidget);
      expect(find.byType(PosterCard), findsWidgets);
      server.held['GET api/v1/movie/155/similar']!.complete();
      await settle(tester);
      expect(find.bySemanticsLabel('Reading More like this'), findsNothing);
      semantics.dispose();
    });

    testWidgets('say a failed read in words and retry it once', (tester) async {
      final server = _server(similar: answered(500, '{"message":"x"}'));
      await _open(tester, server);

      expect(
        find.textContaining('More like this could not be read.'),
        findsOneWidget,
      );
      final retry = find.text('Retry');
      expect(retry, findsOneWidget);
      expect(
        tester
            .getSize(
              find.ancestor(of: retry, matching: find.byType(TextButton)),
            )
            .height,
        greaterThanOrEqualTo(48),
      );
      expect(server.reads('movie/155/similar'), hasLength(1));
      await tester.tap(retry);
      await settle(tester);
      expect(server.reads('movie/155/similar'), hasLength(2));
    });

    testWidgets('stop reading pages after one failure and offer a retry', (
      tester,
    ) async {
      final first = results('similar_movie');
      final server = _server(similar: _page(first, pages: 3));
      await _open(tester, server);
      final rail = tester.getCenter(_card(_titleOf(first.first)));
      server.set(
        'GET api/v1/movie/155/similar',
        answered(500, '{"message":"x"}'),
      );

      for (var step = 0; step < 12; step++) {
        await tester.dragFrom(rail, const Offset(-700, 0));
        await settle(tester);
      }

      expect(server.reads('movie/155/similar'), hasLength(2));
      expect(
        find.textContaining('More titles could not be read.'),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);

      server.set(
        'GET api/v1/movie/155/similar',
        _page(first, page: 2, pages: 3),
      );
      await tester.tap(find.text('Retry'));
      await settle(tester);
      expect(server.reads('movie/155/similar'), hasLength(3));
      expect(
        find.textContaining('More titles could not be read.'),
        findsNothing,
      );
    });

    testWidgets('read no further page when the last one was reached', (
      tester,
    ) async {
      final first = results('similar_movie');
      final server = _server(similar: _page(first));
      await _open(tester, server);
      final rail = tester.getCenter(_card(_titleOf(first.first)));

      for (var step = 0; step < 12; step++) {
        await tester.dragFrom(rail, const Offset(-700, 0));
        await settle(tester);
      }

      expect(server.reads('movie/155/similar'), hasLength(1));
    });
  });

  group('at 320 dp with large text', () {
    for (final scale in [for (var i = 0; i <= 8; i++) 1.0 + i * 0.25]) {
      for (final (theme, trueBlack, mode) in [
        (Brightness.light, false, 'light'),
        (Brightness.dark, false, 'dark'),
        (Brightness.dark, true, 'true black'),
      ]) {
        testWidgets('the rails hold at text $scale, $mode', (tester) async {
          final semantics = tester.ensureSemantics();
          final base = results('recommendations_movie');
          final server = _server(
            recommendations: _page([
              _standing(base.first, status: 3),
              _standing(base[1], status: 5),
              _standing(base[2], status: 4),
              ...base.skip(3).take(3),
            ]),
          );
          await _open(
            tester,
            server,
            size: const Size(narrowWidth, 9000),
            textScale: scale,
            brightness: theme,
            trueBlack: trueBlack,
          );

          expect(tester.takeException(), isNull);
          for (final heading in ['Cast', 'More like this', 'Recommended']) {
            expectTextFits(find.text(heading));
          }
          final card = _card(_titleOf(base.first)).first;
          expect(tester.getSize(card).height, greaterThanOrEqualTo(48));
          expect(tester.getSize(card).width, greaterThanOrEqualTo(48));
          expect(
            find.descendant(
              of: card,
              matching: find.byIcon(Icons.hourglass_top),
            ),
            findsOneWidget,
          );
          await expectAccessibleThroughout(tester, bothThemes: false);
          expect(tester.takeException(), isNull);
          semantics.dispose();
        });
      }
    }

    testWidgets('a failed rail holds at 320 dp and 300% text', (tester) async {
      final server = _server(similar: answered(500, '{"message":"x"}'));
      await _open(
        tester,
        server,
        size: const Size(narrowWidth, 9000),
        textScale: 3,
      );

      expect(tester.takeException(), isNull);
      expectTextFits(find.textContaining('More like this could not be read.'));
      expectTextFits(find.text('More like this'));
      expect(
        tester
            .getSize(
              find.ancestor(
                of: find.text('Retry'),
                matching: find.byType(TextButton),
              ),
            )
            .height,
        greaterThanOrEqualTo(48),
      );
    });
  });
}
