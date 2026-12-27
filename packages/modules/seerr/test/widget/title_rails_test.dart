import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/src/screens/extras_controllers.dart';
import 'package:seerr/src/screens/title_rails.dart';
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

Future<GoRouter> _open(
  WidgetTester tester,
  FakeSeerr server, {
  String at = _movie,
  Size size = const Size(400, 3000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  ArtworkLoader? artwork,
}) {
  return openSeerr(
    tester,
    server,
    at: at,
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

ImageProvider<Object> _unwrap(ImageProvider<Object> provider) =>
    provider is ResizeImage ? _unwrap(provider.imageProvider) : provider;

List<ImageProvider<Object>> _providers(WidgetTester tester) => [
  for (final element in find.byType(Image).evaluate())
    _unwrap((element.widget as Image).image),
];

HeldServer _held() => HeldServer()
  ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
  ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
  ..set('GET api/v1/settings/public', ok(fixture('settings_public')))
  ..set('GET api/v1/movie/155', ok(fixture('movie_credits')))
  ..set('GET api/v1/movie/155/similar', ok(fixture('similar_movie')))
  ..set(
    'GET api/v1/movie/155/recommendations',
    ok(fixture('recommendations_movie')),
  );

Finder _refreshButton() => find.byIcon(Icons.refresh);

ShelfController _controller(WidgetTester tester) {
  final element = tester.element(find.byType(TitleRail).first);
  final rail = element.widget as TitleRail;
  return ProviderScope.containerOf(element)
      .read(shelfProvider(rail.shelf).notifier);
}

Future<void> _pull(WidgetTester tester) async {
  expect(find.byType(RefreshIndicator), findsOneWidget);
  unawaited(
    tester.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh(),
  );
}

Future<void> _press(WidgetTester tester) => tester.tap(_refreshButton());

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
      expect(find.byType(Image), findsNothing);
      expect(_providers(tester).whereType<NetworkImage>(), isEmpty);
      expect(find.byType(CastRail), findsOneWidget);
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
      final semantics = tester.ensureSemantics();
      final server = _server(similar: answered(500, '{"message":"x"}'));
      await _open(tester, server);

      expect(
        find.textContaining('More like this could not be read.'),
        findsOneWidget,
      );
      expect(
        tester
            .getSemantics(find.text('More like this'))
            .flagsCollection
            .isHeader,
        isTrue,
      );
      semantics.dispose();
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

    testWidgets('say a page is being read, as a live region', (tester) async {
      final semantics = tester.ensureSemantics();
      final first = results('similar_movie');
      final server = _held()
        ..set('GET api/v1/movie/155/similar', _page(first, pages: 3));
      await _open(tester, server);
      final rail = tester.getCenter(_card(_titleOf(first.first)));
      server.held['GET api/v1/movie/155/similar'] = Completer<void>();

      for (
        var step = 0;
        step < 12 && find.text('Reading more titles').evaluate().isEmpty;
        step++
      ) {
        await tester.dragFrom(rail, const Offset(-700, 0));
        await tester.pump(const Duration(milliseconds: 300));
      }

      expect(find.text('Reading more titles'), findsOneWidget);
      expect(
        tester
            .getSemantics(find.text('Reading more titles'))
            .flagsCollection
            .isLiveRegion,
        isTrue,
      );
      server.held['GET api/v1/movie/155/similar']!.complete();
      await settle(tester);
      expect(find.text('Reading more titles'), findsNothing);
      semantics.dispose();
    });

    testWidgets('show the rating of each poster', (tester) async {
      await _open(tester, _server());

      final first = results('similar_movie').first;
      expect(first['voteAverage'], isNotNull);
      expect(
        find.descendant(
          of: _card(_titleOf(first)),
          matching: find.byIcon(Icons.star),
        ),
        findsOneWidget,
      );
    });

    testWidgets('read a series page as series', (tester) async {
      final server = FakeSeerr()
        ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
        ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
        ..set('GET api/v1/settings/public', ok(fixture('settings_public')))
        ..set('GET api/v1/tv/1396', ok(fixture('tv_credits')))
        ..set('GET api/v1/tv/1396/similar', ok(fixture('similar_tv')));
      final router = await _open(
        tester,
        server,
        at: 'seerr/titles/series/1396',
      );
      final first = results('similar_tv').first;
      final name = first['name']! as String;

      final card = _card(name);
      expect(card, findsOneWidget);
      expect(tester.widget<PosterCard>(card).kind, MediaKind.series);
      expect(
        find.descendant(of: card, matching: find.textContaining('Series')),
        findsWidgets,
      );

      await tapOn(tester, card);

      expect(
        router.state.uri.path,
        '/instances/i1/seerr/titles/series/${first['id']}',
      );
    });

    testWidgets('a rail is read again when a poster page is left', (
      tester,
    ) async {
      final server = _server();
      final router = await _open(tester, server);
      expect(server.reads('movie/155/similar'), hasLength(1));
      final first = results('similar_movie').first;

      await tapOn(tester, _card(_titleOf(first)));
      expect(server.reads('movie/155/similar'), hasLength(1));
      router.pop();
      await settle(tester);

      expect(server.reads('movie/155/similar'), hasLength(2));
      expect(_card(_titleOf(first)), findsOneWidget);
    });

    for (final (how, refresh)
        in <(String, Future<void> Function(WidgetTester))>[
          ('the refresh button', _press),
          ('pulling down', _pull),
        ]) {
      testWidgets('$how reads the rails again and keeps the posters', (
        tester,
      ) async {
        final server = _held();
        await _open(tester, server);
        final first = results('similar_movie').first;
        expect(server.reads('movie/155/similar'), hasLength(1));
        expect(server.reads('movie/155/recommendations'), hasLength(1));
        server.held['GET api/v1/movie/155/similar'] = Completer<void>();

        await refresh(tester);
        await tester.pump(const Duration(milliseconds: 600));

        expect(server.reads('movie/155/similar'), hasLength(2));
        expect(server.reads('movie/155/recommendations'), hasLength(2));
        expect(_card(_titleOf(first)), findsOneWidget);
        expect(find.bySemanticsLabel('Reading More like this'), findsNothing);
        server.held['GET api/v1/movie/155/similar']!.complete();
        await settle(tester);
        expect(_card(_titleOf(first)), findsOneWidget);
      });

      testWidgets('$how says an older rail is shown when reading fails', (
        tester,
      ) async {
        final server = _held();
        await _open(tester, server);
        final first = results('similar_movie').first;
        const stale =
            'Showing More like this as it was last read. Reading it again failed.';
        expect(find.text(stale), findsNothing);
        server.set(
          'GET api/v1/movie/155/similar',
          answered(500, '{"message":"x"}'),
        );

        await refresh(tester);
        await settle(tester);

        expect(find.text(stale), findsOneWidget);
        expect(_card(_titleOf(first)), findsOneWidget);
        final retry = find.descendant(
          of: find
              .ancestor(of: find.text(stale), matching: find.byType(Column))
              .first,
          matching: find.text('Retry'),
        );
        expect(
          tester
              .getSize(
                find.ancestor(of: retry, matching: find.byType(TextButton)),
              )
              .height,
          greaterThanOrEqualTo(48),
        );
        server.set(
          'GET api/v1/movie/155/similar',
          ok(fixture('similar_movie')),
        );
        await tapOn(tester, retry);
        expect(find.text(stale), findsNothing);
        expect(_card(_titleOf(first)), findsOneWidget);
      });
    }

    testWidgets('read no page while the rail is being read again', (
      tester,
    ) async {
      final first = results('similar_movie');
      final server = _held()
        ..set('GET api/v1/movie/155/similar', _page(first, pages: 3));
      await _open(tester, server);
      final rail = tester.getCenter(_card(_titleOf(first.first)));
      server.held['GET api/v1/movie/155/similar'] = Completer<void>();

      await tester.tap(_refreshButton());
      await tester.pump(const Duration(milliseconds: 600));
      expect(server.reads('movie/155/similar'), hasLength(2));
      for (var step = 0; step < 12; step++) {
        await tester.dragFrom(rail, const Offset(-700, 0));
        await tester.pump(const Duration(milliseconds: 300));
      }

      expect(server.reads('movie/155/similar'), hasLength(2));
      server.held['GET api/v1/movie/155/similar']!.complete();
      await settle(tester);
      expect(server.reads('movie/155/similar'), hasLength(3));
      expect(server.reads('movie/155/similar').last.query, {
        'page': ['2'],
      });
    });

    testWidgets('a page asked for during a read of the rail is not read', (
      tester,
    ) async {
      final first = results('similar_movie');
      final server = _held()
        ..set('GET api/v1/movie/155/similar', _page(first, pages: 3));
      await _open(tester, server);
      final controller = _controller(tester);
      server.held['GET api/v1/movie/155/similar'] = Completer<void>();
      await tester.tap(_refreshButton());
      await tester.pump(const Duration(milliseconds: 600));
      expect(server.reads('movie/155/similar'), hasLength(2));

      unawaited(controller.more());
      unawaited(controller.more());
      await tester.pump();

      expect(server.reads('movie/155/similar'), hasLength(2));
      server.held['GET api/v1/movie/155/similar']!.complete();
      await settle(tester);
    });

    testWidgets('a page asked for twice at once is read once', (tester) async {
      final first = results('similar_movie');
      final server = _held()
        ..set('GET api/v1/movie/155/similar', _page(first, pages: 3));
      await _open(tester, server);
      final controller = _controller(tester);
      server.held['GET api/v1/movie/155/similar'] = Completer<void>();

      unawaited(controller.more());
      unawaited(controller.more());
      await tester.pump();

      expect(server.reads('movie/155/similar'), hasLength(2));
      server.held['GET api/v1/movie/155/similar']!.complete();
      await settle(tester);
      expect(server.reads('movie/155/similar'), hasLength(2));
    });

    testWidgets('ask once when a retry is pressed twice', (tester) async {
      final first = results('similar_movie');
      final server = _held()
        ..set('GET api/v1/movie/155/similar', _page(first, pages: 3));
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
      server.set(
        'GET api/v1/movie/155/similar',
        _page(first, page: 2, pages: 3),
      );
      server.held['GET api/v1/movie/155/similar'] = Completer<void>();
      final retry = find.text('Retry');

      await tester.tap(retry);
      await tester.tap(retry);
      await tester.pump();

      expect(server.reads('movie/155/similar'), hasLength(3));
      server.held['GET api/v1/movie/155/similar']!.complete();
      await settle(tester);
      expect(server.reads('movie/155/similar'), hasLength(3));
    });

    testWidgets('keep a rail free of titles it already shows', (tester) async {
      final first = results('similar_movie');
      final server = _server(similar: _page(first, pages: 3));
      await _open(tester, server);
      final rail = tester.getCenter(_card(_titleOf(first.first)));

      for (var step = 0; step < 14; step++) {
        await tester.dragFrom(rail, const Offset(-700, 0));
        await settle(tester);
      }

      expect(server.reads('movie/155/similar'), hasLength(2));
      final railWidget = tester.widget<PosterRail>(
        find.byWidgetPredicate(
          (widget) => widget is PosterRail && widget.title == 'More like this',
        ),
      );
      expect(railWidget.itemCount, first.length);
    });

    testWidgets('page again after a failed page and a read of the rail', (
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
      expect(
        find.textContaining('More titles could not be read.'),
        findsOneWidget,
      );
      expect(server.reads('movie/155/similar'), hasLength(2));
      server.set('GET api/v1/movie/155/similar', _page(first, pages: 3));

      await tapOn(tester, _refreshButton());

      expect(
        find.textContaining('More titles could not be read.'),
        findsNothing,
      );
      expect(server.reads('movie/155/similar'), hasLength(4));
      expect(server.reads('movie/155/similar').last.query, {
        'page': ['2'],
      });
    });

    testWidgets('a cast card opens the person page by its tap action', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final router = await _open(tester, _server());
      final credits = recorded('movie_credits')['credits']! as _Map;
      final name =
          ((credits['cast']! as List<Object?>).first! as _Map)['name']!
              as String;

      tester.semantics.tap(
        find.semantics.byLabel(RegExp('^${RegExp.escape(name)}, ')),
      );
      await settle(tester);

      expect(router.state.uri.path, startsWith('/instances/i1/seerr/people/'));
      semantics.dispose();
    });

    testWidgets('leave out the cast rail when there is no cast', (
      tester,
    ) async {
      final movie = recorded('movie_credits');
      final credits = movie['credits']! as _Map;
      final server = _server()
        ..set(
          'GET api/v1/movie/155',
          json({
            ...movie,
            'credits': {...credits, 'cast': <Object?>[]},
          }),
        );
      await _open(tester, server);

      expect(find.byType(CastRail), findsNothing);
      expect(find.text('Cast'), findsNothing);
      expect(find.text('More like this'), findsOneWidget);
    });

    testWidgets('See all lists every member of the cast', (tester) async {
      await _open(tester, _server());
      final credits = recorded('movie_credits')['credits']! as _Map;
      final cast = (credits['cast']! as List<Object?>).take(40).toList();
      final last = (cast.last! as _Map)['name']! as String;
      expect(cast.length, greaterThan(3));

      await tapOn(tester, find.text('See all'));

      expect(
        tester.widget<CastListScreen>(find.byType(CastListScreen)).cast,
        hasLength(cast.length),
      );
      await tester.scrollUntilVisible(
        find.descendant(
          of: find.byType(CastListScreen),
          matching: find.text(last),
        ),
        300,
        maxScrolls: 200,
        scrollable: find.descendant(
          of: find.byType(CastListScreen),
          matching: find.byType(Scrollable),
        ),
      );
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
