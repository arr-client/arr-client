import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:radarr/src/screens/movie_steps.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/library_support.dart';

class _Navigator extends Fake implements AppNavigator {}

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

Movie _movie(int id, String sortTitle, {bool monitored = true}) => Movie(
  ref: movieRef(id),
  title: 'T$id',
  sortTitle: sortTitle,
  monitored: monitored,
  state: ItemState.missing,
);

FakeRadarr _server() {
  final base = recorded('movie', 2);
  final movies = <Map<String, Object?>>[];
  for (final (id, title, sort) in [
    (4, 'Beta', 'beta'),
    (2, 'Alpha Upper', 'Alpha'),
    (3, 'Gamma', 'gamma'),
    (9, 'Tie Nine', 'tie'),
    (10, 'Tie Ten', 'tie'),
  ]) {
    movies.add({...base, 'id': id, 'title': title, 'sortTitle': sort});
  }
  return FakeRadarr()..movies = movies;
}

const _order = [2, 4, 3, 9, 10];

String _title(FakeRadarr server, int id) =>
    '${server.movies.singleWhere((m) => m['id'] == id)['title']}';

class _Screens {
  _Screens(this.server) : harness = Harness(server);

  final FakeRadarr server;
  final Harness harness;
  ThemeData theme = ArrTheme.light();
  GoRouter? router;

  Future<void> open(
    WidgetTester tester,
    int id, {
    double width = 412,
    double textScale = 1,
    bool cached = true,
  }) async {
    useScreenSize(tester, width, 4000);
    if (cached) await succeed(harness.library.list());
    final base = harness.context;
    final context = InstanceContext(
      instance: base.instance,
      http: base.http,
      artwork: _NoArtwork(),
      navigator: _Navigator(),
      cache: base.cache,
      logger: base.logger,
    );
    final screen = RadarrModule().routes().first;
    final created = router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (context, state) => const Scaffold()),
        GoRoute(
          path: '/instances/:instanceId/${screen.path}',
          builder: (builderContext, state) =>
              screen.builder(builderContext, context, state.pathParameters),
        ),
      ],
    );
    addTearDown(created.dispose);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp.router(
          theme: theme,
          localizationsDelegates: const [
            RadarrLocalizations.delegate,
            ...uiLocalizationsDelegates,
          ],
          supportedLocales: RadarrLocalizations.supportedLocales,
          routerConfig: created,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    );
    created.push<void>('/instances/i1/radarr/movies/$id').ignore();
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    router!.pop();
    await tester.pumpAndSettle();
  }
}

void _semanticTest(
  String name,
  Future<void> Function(WidgetTester tester) body,
) {
  testWidgets(name, (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await body(tester);
    } finally {
      handle.dispose();
    }
  });
}

void main() {
  group('the neighbours of a movie', () {
    final all = [
      _movie(3, 'b'),
      _movie(1, 'a'),
      _movie(2, 'b'),
      _movie(4, 'c'),
    ];

    test('are the ones before and after it by sort title, then list place', () {
      final middle = movieNeighbours(all, movieRef(2));

      expect(middle.previous?.ref, movieRef(3));
      expect(middle.next?.ref, movieRef(4));
      expect(movieNeighbours(all, movieRef(3)).previous?.ref, movieRef(1));
      expect(movieNeighbours(all, movieRef(3)).next?.ref, movieRef(2));
    });

    test('break a tie as the library list does, not by id as text', () {
      final tied = [_movie(9, 't'), _movie(10, 't'), _movie(11, 't')];

      expect(movieNeighbours(tied, movieRef(9)).previous, isNull);
      expect(movieNeighbours(tied, movieRef(9)).next?.ref, movieRef(10));
      expect(movieNeighbours(tied, movieRef(10)).next?.ref, movieRef(11));
      expect(movieNeighbours(tied, movieRef(11)).previous?.ref, movieRef(10));
      final reversed = [_movie(10, 't'), _movie(9, 't')];
      expect(movieNeighbours(reversed, movieRef(10)).next?.ref, movieRef(9));
      expect(
        movieNeighbours(reversed, movieRef(9)).previous?.ref,
        movieRef(10),
      );
    });

    test('order mixed-case sort titles without regard to case', () {
      final mixed = [
        _movie(1, 'b'),
        _movie(2, 'A'),
        _movie(3, 'C'),
        _movie(4, 'a'),
      ];

      expect(movieNeighbours(mixed, movieRef(2)).next?.ref, movieRef(4));
      expect(movieNeighbours(mixed, movieRef(4)).next?.ref, movieRef(1));
      expect(movieNeighbours(mixed, movieRef(1)).next?.ref, movieRef(3));
      expect(movieNeighbours(mixed, movieRef(3)).previous?.ref, movieRef(1));
    });

    test('stop at the first and the last, without wrapping round', () {
      expect(movieNeighbours(all, movieRef(1)).previous, isNull);
      expect(movieNeighbours(all, movieRef(1)).next?.ref, movieRef(3));
      expect(movieNeighbours(all, movieRef(4)).next, isNull);
      expect(movieNeighbours(all, movieRef(4)).previous?.ref, movieRef(2));
    });

    test('are none for a movie the list does not hold, or alone', () {
      expect(movieNeighbours(all, movieRef(9)).previous, isNull);
      expect(movieNeighbours(all, movieRef(9)).next, isNull);
      expect(movieNeighbours(const [], movieRef(1)).next, isNull);
      final alone = movieNeighbours([_movie(1, 'a')], movieRef(1));
      expect(alone.previous, isNull);
      expect(alone.next, isNull);
    });

    test('count unmonitored movies', () {
      final mixed = [
        _movie(1, 'a'),
        _movie(2, 'b', monitored: false),
        _movie(3, 'c'),
      ];

      expect(movieNeighbours(mixed, movieRef(1)).next?.ref, movieRef(2));
      expect(movieNeighbours(mixed, movieRef(3)).previous?.ref, movieRef(2));
    });
  });

  group('the movie page', () {
    _semanticTest('steps to the movie before and after it', (tester) async {
      final server = _server();
      final screens = _Screens(server);
      await screens.open(tester, _order[1]);

      expect(find.text('Previous movie'), findsOneWidget);
      expect(find.text('Next movie'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Previous movie: ${_title(server, _order[0])}'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Next movie: ${_title(server, _order[2])}'),
        findsOneWidget,
      );
    });

    _semanticTest('Next opens the next movie and Previous the previous', (
      tester,
    ) async {
      final server = _server();
      final screens = _Screens(server);
      await screens.open(tester, _order[1]);

      await tester.tap(find.text('Next movie'));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('Previous movie: ${_title(server, _order[1])}'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Next movie: ${_title(server, _order[3])}'),
        findsOneWidget,
      );
      await screens.back(tester);
      await screens.open(tester, _order[1]);

      await tester.tap(find.text('Previous movie'));
      await tester.pumpAndSettle();

      expect(find.text('Previous movie'), findsNothing);
      expect(
        find.bySemanticsLabel('Next movie: ${_title(server, _order[1])}'),
        findsOneWidget,
      );
    });

    _semanticTest('a movie tied on sort title steps by the list order', (
      tester,
    ) async {
      final server = _server();
      final screens = _Screens(server);
      await screens.open(tester, 9);

      expect(
        find.bySemanticsLabel('Previous movie: ${_title(server, 3)}'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Next movie: ${_title(server, 10)}'),
        findsOneWidget,
      );
      await screens.open(tester, 10);

      expect(
        find.bySemanticsLabel('Previous movie: ${_title(server, 9)}'),
        findsOneWidget,
      );
      expect(find.text('Next movie'), findsNothing);
    });

    _semanticTest('Back returns to where the user came from', (tester) async {
      final screens = _Screens(_server());
      await screens.open(tester, _order[1]);

      await tester.tap(find.text('Next movie'));
      await tester.pumpAndSettle();
      await screens.back(tester);

      expect(find.text('Next movie'), findsNothing);
      expect(find.text('Previous movie'), findsNothing);
      expect(find.byType(AppBar), findsNothing);
    });

    _semanticTest('the first has no Previous and the last no Next', (
      tester,
    ) async {
      final screens = _Screens(_server());
      await screens.open(tester, _order.first);

      expect(find.text('Previous movie'), findsNothing);
      expect(find.text('Next movie'), findsOneWidget);
      await screens.open(tester, _order.last);

      expect(find.text('Previous movie'), findsOneWidget);
      expect(find.text('Next movie'), findsNothing);
    });

    _semanticTest('shows nothing when the library is not saved', (
      tester,
    ) async {
      final screens = _Screens(_server());
      await screens.open(tester, _order[1], cached: false);

      expect(find.text('Previous movie'), findsNothing);
      expect(find.text('Next movie'), findsNothing);
    });

    _semanticTest('shows nothing for an empty saved library', (tester) async {
      final server = _server();
      final screens = _Screens(server);
      final held = server.movies;
      server.movies = [];
      await succeed(screens.harness.library.list());
      server.movies = held;
      await screens.open(tester, _order[1], cached: false);

      expect(find.text('Previous movie'), findsNothing);
      expect(find.text('Next movie'), findsNothing);
    });

    _semanticTest('shows nothing for the only movie', (tester) async {
      final server = _server()..movies.removeWhere((m) => m['id'] != 4);
      final screens = _Screens(server);
      await screens.open(tester, 4);

      expect(find.text('Previous movie'), findsNothing);
      expect(find.text('Next movie'), findsNothing);
    });

    _semanticTest('steps through unmonitored movies too', (tester) async {
      final server = _server();
      server.movies.singleWhere((m) => m['id'] == _order[2])['monitored'] =
          false;
      final screens = _Screens(server);
      await screens.open(tester, _order[1]);

      expect(
        find.bySemanticsLabel('Next movie: ${_title(server, _order[2])}'),
        findsOneWidget,
      );
    });

    _semanticTest('a neighbour deleted on the server opens the gone page', (
      tester,
    ) async {
      final server = _server();
      final screens = _Screens(server);
      await screens.open(tester, _order[1]);
      server.movies.removeWhere((m) => m['id'] == _order[2]);

      await tester.tap(find.text('Next movie'));
      await tester.pumpAndSettle();

      expect(find.text('This item no longer exists on the server.'), findsOne);
    });

    _semanticTest('a library reordered on the server changes only the next '
        'page', (tester) async {
      final server = _server();
      final screens = _Screens(server);
      await screens.open(tester, _order[1]);
      server.movies.singleWhere((m) => m['id'] == 3)['sortTitle'] = 'alpha0';
      await succeed(screens.harness.library.list());

      await tester.tap(find.text('Next movie'));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('Previous movie: ${_title(server, 2)}'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Next movie: ${_title(server, 4)}'),
        findsOneWidget,
      );
    });

    _semanticTest('asks the server for no list to step', (tester) async {
      final server = _server();
      final screens = _Screens(server);
      await screens.open(tester, _order[1]);
      final before = server.requests.length;

      await tester.tap(find.text('Next movie'));
      await tester.pumpAndSettle();

      final added = server.requests.skip(before).map((r) => r.path);
      expect(added.where((path) => path == 'api/v3/movie'), isEmpty);
    });

    _semanticTest('the buttons are 48 dp and named for TalkBack', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final server = _server();
      final screens = _Screens(server);
      await screens.open(tester, _order[1]);

      for (final word in ['Previous movie', 'Next movie']) {
        final size = tester.getSize(find.widgetWithText(OutlinedButton, word));
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Next movie: ${_title(server, _order[2])}'),
        ),
        matchesSemantics(
          label: 'Next movie: ${_title(server, _order[2])}',
          isButton: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    for (final (name, theme, dark) in [
      ('light', ArrTheme.light(), false),
      ('dark', ArrTheme.dark(), true),
      ('true black', ArrTheme.dark(trueBlack: true), true),
    ]) {
      for (final scale in [largestTextScale, 3.0]) {
        _semanticTest('fits 320 dp at ${scale * 100}% text in $name', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          final screens = _Screens(_server())..theme = theme;
          await screens.open(
            tester,
            _order[1],
            width: narrowWidth,
            textScale: scale,
          );

          final shown = Theme.of(tester.element(find.text('Next movie')));
          expect(shown.brightness, dark ? Brightness.dark : Brightness.light);
          if (name == 'true black') {
            expect(shown.scaffoldBackgroundColor, Colors.black);
          } else if (dark) {
            expect(
              shown.scaffoldBackgroundColor.computeLuminance(),
              lessThan(0.1),
            );
          }
          expect(find.text('Previous movie'), findsOneWidget);
          expect(find.text('Next movie'), findsOneWidget);
          expect(tester.takeException(), isNull);
          expectTextFits(find.text('Previous movie'));
          expectTextFits(find.text('Next movie'));
          await expectAccessibleThroughout(
            tester,
            bothThemes: false,
            pages: 250,
          );
          semantics.dispose();
        });
      }
    }
  });
}
