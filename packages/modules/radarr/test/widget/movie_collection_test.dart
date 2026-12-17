import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:radarr/src/movie_route.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/library_support.dart';

const _collectionPath = 'api/v3/collection';

Map<String, Object?> _recorded() =>
    ((jsonDecode(
                  File('test/fixtures/versions/7.0.3.10918/collection.json')
                      .readAsStringSync(),
                )!
                as List<Object?>)
            .first!)
        as Map<String, Object?>;

Map<String, Object?> _film(
  int index,
  int tmdbId,
  String title, {
  bool existing = false,
  bool excluded = false,
  String status = 'released',
}) => {
  ...(_recorded()['movies']! as List<Object?>)[index]! as Map<String, Object?>,
  'tmdbId': tmdbId,
  'title': title,
  'isExisting': existing,
  'isExcluded': excluded,
  'status': status,
};

List<Map<String, Object?>> _films() => [
  _film(0, 862, 'Current Film', existing: true),
  _film(1, 653, 'Downloaded Film', existing: true),
  _film(2, 19, 'Downloading Film', existing: true),
  _film(3, 10193, 'Missing Film'),
  _film(4, 301528, 'Unreleased Film', status: 'announced'),
  _film(3, 99001, 'Excluded Film', excluded: true),
  _film(1, 863, 'Unsaved Film', existing: true),
];

List<Object?> _collections([List<Map<String, Object?>>? films]) => [
  {..._recorded(), 'movies': films ?? _films()},
];

class _Navigator extends Fake implements AppNavigator {}

class _Pictures implements ArtworkLoader {
  var allowed = true;

  final requested = <Uri>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    if (!allowed) return null;
    requested.add(image.remoteUrl!);
    return const AssetImage('picture');
  }
}

List<Map<String, Object?>> _library() =>
    (jsonDecode(
              File('test/fixtures/versions/7.0.3.10918/movie.json')
                  .readAsStringSync(),
            )!
            as List<Object?>)
        .cast<Map<String, Object?>>();

FakeRadarr _server() => FakeRadarr()
  ..movies = _library()
  ..queue = [FakeRadarr.recordedQueue().first]
  ..answers[_collectionPath] = jsonAnswer(_collections());

int _reads(FakeRadarr server) =>
    server.requests.where((request) => request.path == _collectionPath).length;

void main() {
  Future<void> pump(
    WidgetTester tester,
    Harness harness, {
    String movieId = '8',
    double width = 1600,
    double height = 4000,
    double textScale = 1,
    ThemeData? theme,
    ArtworkLoader? artwork,
    bool cached = true,
    Duration libraryAge = Duration.zero,
    bool settle = true,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    harness.cache.snapshotFetchedAt = DateTime.now().toUtc().subtract(
      libraryAge,
    );
    if (cached) await succeed(harness.library.list());
    final context = harness.context;
    final instance = InstanceContext(
      instance: context.instance,
      http: context.http,
      artwork: artwork ?? (_Pictures()..allowed = false),
      navigator: _Navigator(),
      cache: context.cache,
      logger: context.logger,
    );
    final screen = RadarrModule().routes().first;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) =>
              screen.builder(context, instance, {'movieId': movieId}),
        ),
        GoRoute(
          path: '/instances/:instanceId/$movieDetailPattern',
          builder: (context, state) => Scaffold(
            body: Text('movie page ${state.pathParameters['movieId']}'),
          ),
        ),
        GoRoute(
          path: '/instances/:instanceId/$collectionsPath',
          builder: (context, state) =>
              const Scaffold(body: Text('collections page')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp.router(
          routerConfig: router,
          theme: theme ?? ArrTheme.light(),
          darkTheme: theme ?? ArrTheme.dark(),
          themeMode: switch (theme?.brightness) {
            null => ThemeMode.system,
            Brightness.dark => ThemeMode.dark,
            Brightness.light => ThemeMode.light,
          },
          localizationsDelegates: const [
            RadarrLocalizations.delegate,
            ...uiLocalizationsDelegates,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> scrollToStrip(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.text('Open collection'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  group('the collection of a movie', () {
    testWidgets('names the collection and each movie with its state', (
      tester,
    ) async {
      final server = _server();
      await pump(tester, Harness(server));

      expect(find.text('Collection'), findsOneWidget);
      expect(find.text('redacted-1'), findsOneWidget);
      for (final title in [
        'Current Film',
        'Downloaded Film',
        'Downloading Film',
        'Missing Film',
        'Unreleased Film',
        'Excluded Film',
        'Unsaved Film',
      ]) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
      expect(find.text('Downloaded'), findsWidgets);
      expect(find.text('Downloading'), findsOneWidget);
      expect(find.text('Missing'), findsOneWidget);
      expect(find.text('Unreleased'), findsOneWidget);
      expect(find.text('On the exclusion list'), findsOneWidget);
      expect(find.text('In your library'), findsOneWidget);
      expect(find.text('This movie'), findsNWidgets(1));
      expect(find.text('Not in your library'), findsNWidgets(3));
      expect(find.text('Open collection'), findsOneWidget);
    });

    testWidgets('each state wears its own colour, an icon and a word', (
      tester,
    ) async {
      await pump(tester, Harness(_server()));
      final colors = ItemStateColors.ofContext(
        tester.element(find.text('Collection')),
      );

      Color? chipColor(String word) {
        final chip = find.ancestor(
          of: find.text(word),
          matching: find.byType(DecoratedBox),
        );
        final box = tester.widget<DecoratedBox>(chip.first);
        return (box.decoration as BoxDecoration).color;
      }

      expect(chipColor('Missing'), colors.missing.container);
      expect(chipColor('Downloading'), colors.downloading.container);
      expect(chipColor('Unreleased'), colors.unreleased.container);
      expect(chipColor('On the exclusion list'), colors.unmonitored.container);
      expect(
        find.descendant(
          of: find
              .ancestor(
                of: find.text('Missing Film'),
                matching: find.byType(Column),
              )
              .first,
          matching: find.byIcon(ItemState.missing.stateIcon),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(ItemState.downloading.stateIcon), findsWidgets);
      expect(find.byIcon(ItemState.downloaded.stateIcon), findsWidgets);
    });

    testWidgets('a downloaded movie of the library is green', (tester) async {
      await pump(tester, Harness(_server()));
      final colors = ItemStateColors.ofContext(
        tester.element(find.text('Collection')),
      );
      final tile = find.ancestor(
        of: find.text('Downloaded Film'),
        matching: find.byType(Column),
      );
      final chip = find.descendant(
        of: tile.first,
        matching: find.byType(StateChip),
      );
      expect(tester.widget<StateChip>(chip).tone, colors.downloaded);
      expect(
        find.descendant(of: chip, matching: find.text('Downloaded')),
        findsOneWidget,
      );
    });

    testWidgets('is read once with GET collection and writes nothing', (
      tester,
    ) async {
      final server = _server();
      await pump(tester, Harness(server));

      expect(_reads(server), 1);
      expect(
        server.requests.where((request) => request.method != HttpMethod.get),
        isEmpty,
      );
    });

    testWidgets('a movie without a collection shows no section and reads '
        'nothing', (tester) async {
      final server = _server();
      await pump(tester, Harness(server), movieId: '1');

      expect(find.text('Collection'), findsNothing);
      expect(find.text('Open collection'), findsNothing);
      expect(_reads(server), 0);
    });

    testWidgets('a collection of one movie shows it alone', (tester) async {
      final server = _server()
        ..answers[_collectionPath] = jsonAnswer(
          _collections([_film(0, 862, 'Current Film', existing: true)]),
        );
      await pump(tester, Harness(server));

      expect(find.text('Current Film'), findsOneWidget);
      expect(find.text('This movie'), findsOneWidget);
      expect(find.text('Open collection'), findsOneWidget);
    });

    testWidgets('a collection Radarr does not list says so', (tester) async {
      final server = _server()
        ..answers[_collectionPath] = jsonAnswer(<Object>[]);
      await pump(tester, Harness(server));

      expect(
        find.text('Radarr does not list this collection.'),
        findsOneWidget,
      );
      expect(find.text('Open collection'), findsNothing);
    });

    testWidgets('a collection of another id is not shown for this movie', (
      tester,
    ) async {
      final other = {
        ..._recorded(),
        'tmdbId': 777,
        'title': 'Another collection',
      };
      final server = _server()..answers[_collectionPath] = jsonAnswer([other]);
      await pump(tester, Harness(server));

      expect(find.text('Another collection'), findsNothing);
      expect(find.text('Current Film'), findsNothing);
      expect(
        find.text('Radarr does not list this collection.'),
        findsOneWidget,
      );
    });

    testWidgets('names the movies beyond the strip', (tester) async {
      final films = [
        for (var index = 0; index < 45; index++)
          _film(3, 500000 + index, 'Film $index'),
        _film(0, 862, 'Current Film', existing: true),
      ];
      final server = _server()
        ..answers[_collectionPath] = jsonAnswer(_collections(films));
      await pump(tester, Harness(server));

      expect(find.text('6 more movies in the collection'), findsOneWidget);
      expect(find.text('Film 44'), findsNothing);
    });

    testWidgets('keeps the current movie when it sits past the limit', (
      tester,
    ) async {
      final films = [
        for (var index = 0; index < 45; index++)
          _film(3, 500000 + index, 'Film $index'),
        _film(0, 862, 'Current Film', existing: true),
      ];
      final server = _server()
        ..answers[_collectionPath] = jsonAnswer(_collections(films));
      await pump(tester, Harness(server));
      await tester.scrollUntilVisible(
        find.text('Current Film'),
        200,
        scrollable: find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable && widget.axis == Axis.horizontal,
            )
            .first,
      );

      expect(find.text('Current Film'), findsOneWidget);
      expect(find.text('This movie'), findsOneWidget);
      expect(find.text('6 more movies in the collection'), findsOneWidget);
    });

    testWidgets('a saved library older than a day leaves the states out', (
      tester,
    ) async {
      await pump(
        tester,
        Harness(_server()),
        libraryAge: const Duration(hours: 25),
      );

      expect(find.text('Downloading'), findsNothing);
      expect(find.text('In your library'), findsNWidgets(3));
      expect(find.textContaining('more than a day old'), findsOneWidget);
      expect(find.text('Missing'), findsOneWidget);
      await tester.tap(find.text('Downloaded Film'));
      await tester.pumpAndSettle();
      expect(find.text('movie page 1'), findsOneWidget);
    });

    testWidgets('a saved library of today keeps the states and no note', (
      tester,
    ) async {
      await pump(
        tester,
        Harness(_server()),
        libraryAge: const Duration(hours: 23),
      );

      expect(find.text('Downloaded'), findsWidgets);
      expect(find.textContaining('more than a day old'), findsNothing);
    });

    testWidgets('builds only the tiles that are on screen', (tester) async {
      final films = [
        _film(0, 862, 'Current Film', existing: true),
        for (var index = 0; index < 30; index++)
          _film(3, 500000 + index, 'Film $index'),
      ];
      final server = _server()
        ..answers[_collectionPath] = jsonAnswer(_collections(films));
      await pump(tester, Harness(server), width: 400);

      expect(find.text('Film 15'), findsNothing);
      expect(find.text('Film 29'), findsNothing);
    });
  });

  group('opening a movie of the strip', () {
    testWidgets('a movie the library has opens its page', (tester) async {
      await pump(tester, Harness(_server()));

      await tester.tap(find.text('Downloaded Film'));
      await tester.pumpAndSettle();

      expect(find.text('movie page 1'), findsOneWidget);
    });

    testWidgets('the downloading movie opens its own page', (tester) async {
      await pump(tester, Harness(_server()));

      await tester.tap(find.text('Downloading Film'));
      await tester.pumpAndSettle();

      expect(find.text('movie page 2'), findsOneWidget);
    });

    testWidgets('a movie the library lacks does not open and says so', (
      tester,
    ) async {
      await pump(tester, Harness(_server()));

      await tester.tap(find.text('Missing Film'));
      await tester.pumpAndSettle();

      expect(find.textContaining('movie page'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Not in your library'), findsWidgets);
    });

    testWidgets('an excluded movie does not open', (tester) async {
      await pump(tester, Harness(_server()));

      await tester.tap(find.text('Excluded Film'));
      await tester.pumpAndSettle();

      expect(find.textContaining('movie page'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('the movie of the page does not open itself', (tester) async {
      await pump(tester, Harness(_server()));

      await tester.tap(find.text('Current Film'));
      await tester.pumpAndSettle();

      expect(find.textContaining('movie page'), findsNothing);
    });

    testWidgets('a movie the library has but this device has not saved is '
        'looked up, then not found', (tester) async {
      final server = _server();
      await pump(tester, Harness(server));

      await tester.tap(find.text('Unsaved Film'));
      await tester.pumpAndSettle();

      expect(
        find.text('This movie is not in the library any more.'),
        findsOneWidget,
      );
      expect(find.textContaining('movie page'), findsNothing);
    });

    testWidgets('Open collection opens the Collections screen', (tester) async {
      await pump(tester, Harness(_server()));

      await tester.tap(find.text('Open collection'));
      await tester.pumpAndSettle();

      expect(find.text('collections page'), findsOneWidget);
    });
  });

  group('when the read is slow or fails', () {
    testWidgets('a slow read does not hold the movie page', (tester) async {
      final server = _server();
      final held = Completer<void>();
      final slow = _Slow(server, held);
      await pump(tester, Harness(slow), settle: false);

      expect(find.text('Details'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsWidgets);
      expect(find.text('Current Film'), findsNothing);
      held.complete();
      await tester.pumpAndSettle();
      expect(find.text('Current Film'), findsOneWidget);
    });

    testWidgets('a failed read says why, offers Retry and keeps the page', (
      tester,
    ) async {
      final server = _server()
        ..answers[_collectionPath] = failedAnswer(const Unreachable());
      await pump(tester, Harness(server));

      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Open collection'), findsNothing);

      server.answers[_collectionPath] = jsonAnswer(_collections());
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsNothing);
      expect(find.text('Current Film'), findsOneWidget);
    });

    testWidgets('a failed refresh keeps the strip and shows its age', (
      tester,
    ) async {
      final server = _server();
      await pump(tester, Harness(server));
      expect(find.byType(StaleNotice), findsNothing);

      server.answers[_collectionPath] = failedAnswer(const Unreachable());
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Current Film'), findsOneWidget);
      expect(find.byType(StaleNotice), findsWidgets);
      expect(find.text('Retry'), findsWidgets);
      expect(
        server.requests.where((request) => request.method != HttpMethod.get),
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the posters', () {
    testWidgets('are asked for, one per movie, from that movie', (
      tester,
    ) async {
      final pictures = _Pictures();
      await pump(tester, Harness(_server()), artwork: pictures);

      final posters = {
        for (final film in _films())
          Uri.parse(
            ((film['images']! as List<Object?>).first!
                    as Map<String, Object?>)['remoteUrl']!
                as String,
          ),
      };
      expect(pictures.requested.toSet().containsAll(posters), isTrue);
      final fanart = Uri.parse(
        (((_films().first['images']! as List<Object?>)[1])!
                as Map<String, Object?>)['remoteUrl']!
            as String,
      );
      expect(
        pictures.requested.where((url) => url == fanart),
        isEmpty,
        reason: 'only posters are drawn in the strip',
      );
    });

    testWidgets('with artwork off a placeholder shows and nothing is asked '
        'for', (tester) async {
      final pictures = _Pictures()..allowed = false;
      await pump(tester, Harness(_server()), artwork: pictures);

      expect(pictures.requested, isEmpty);
      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.movie_outlined), findsWidgets);
      expect(find.text('Missing Film'), findsOneWidget);
    });

    testWidgets('fit the 2 by 3 frame of the tile', (tester) async {
      await pump(tester, Harness(_server()));

      final poster = find.descendant(
        of: find
            .ancestor(
              of: find.text('Missing Film'),
              matching: find.byType(Column),
            )
            .first,
        matching: find.byType(ArtworkPoster),
      );
      final size = tester.getSize(poster);
      expect(size.width * 3, closeTo(size.height * 2, 0.5));
      final tile = tester.getRect(
        find
            .ancestor(
              of: find.text('Missing Film'),
              matching: find.byType(DecoratedBox),
            )
            .last,
      );
      expect(tile.contains(tester.getRect(poster).topLeft), isTrue);
      expect(tile.contains(tester.getRect(poster).bottomRight), isTrue);
    });
  });

  group('for TalkBack', () {
    testWidgets('a tile is one stop saying title, year, state and whether it '
        'opens', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, Harness(_server()));

      expect(
        find.bySemanticsLabel(RegExp(r'^Downloaded Film, \d{4}, Downloaded$')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          RegExp(r'^Missing Film, \d{4}, Missing, Not in your library$'),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Current Film, \d{4}, .*This movie$')),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp(r'^Downloaded Film'))),
        isSemantics(isButton: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp(r'^Missing Film'))),
        isNot(isSemantics(isButton: true)),
      );
      semantics.dispose();
    });
  });

  for (final (width, scale) in [
    (narrowWidth, 1.0),
    (narrowWidth, largestTextScale),
    (narrowWidth, 3.0),
  ]) {
    group('at ${(scale * 100).round()}% text on $width dp', () {
      for (final title in [
        'Short',
        'A Very Long Film Title That Keeps Going On',
      ]) {
        testWidgets('with the title $title in light, dark and true black', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          final films = _films();
          films[0]['title'] = title;
          final server = _server()
            ..answers[_collectionPath] = jsonAnswer(_collections(films));
          await pump(
            tester,
            Harness(server),
            width: width,
            height: 640,
            textScale: scale,
          );
          await scrollToStrip(tester);

          expect(find.text(title), findsOneWidget);
          await expectAccessibleThroughout(
            tester,
            scrollable: find.byType(Scrollable).first,
            pages: 80,
          );
          semantics.dispose();
        });
      }

      for (final title in [
        'Short',
        'A Very Long Film Title That Keeps Going On',
      ]) {
        testWidgets(
          'with the title $title and a library saved over a day ago in light, '
          'dark and true black',
          (tester) async {
            final semantics = tester.ensureSemantics();
            final films = _films();
            films[0]['title'] = title;
            final server = _server()
              ..answers[_collectionPath] = jsonAnswer(_collections(films));
            await pump(
              tester,
              Harness(server),
              width: width,
              height: 640,
              textScale: scale,
              libraryAge: const Duration(hours: 25),
            );
            await scrollToStrip(tester);

            expect(find.textContaining('more than a day old'), findsOneWidget);
            await expectAccessibleThroughout(
              tester,
              scrollable: find.byType(Scrollable).first,
              pages: 80,
            );
            expect(tester.takeException(), isNull);
            semantics.dispose();
          },
        );
      }

      testWidgets('a collection of one movie and a library saved over a day '
          'ago', (tester) async {
        final semantics = tester.ensureSemantics();
        final server = _server()
          ..answers[_collectionPath] = jsonAnswer(
            _collections([_film(0, 862, 'Current Film', existing: true)]),
          );
        await pump(
          tester,
          Harness(server),
          width: width,
          height: 640,
          textScale: scale,
          libraryAge: const Duration(hours: 25),
        );
        await scrollToStrip(tester);

        expect(find.textContaining('more than a day old'), findsOneWidget);
        await expectAccessibleThroughout(
          tester,
          scrollable: find.byType(Scrollable).first,
          pages: 80,
        );
        expect(tester.takeException(), isNull);
        semantics.dispose();
      });

      testWidgets('a collection of one movie', (tester) async {
        final semantics = tester.ensureSemantics();
        final server = _server()
          ..answers[_collectionPath] = jsonAnswer(
            _collections([_film(0, 862, 'Current Film', existing: true)]),
          );
        await pump(
          tester,
          Harness(server),
          width: width,
          height: 640,
          textScale: scale,
        );
        await scrollToStrip(tester);

        expect(find.text('Current Film'), findsOneWidget);
        await expectAccessibleThroughout(
          tester,
          scrollable: find.byType(Scrollable).first,
          pages: 80,
        );
        semantics.dispose();
      });

      testWidgets('every tile is reached by scrolling the strip', (
        tester,
      ) async {
        await pump(
          tester,
          Harness(_server()),
          width: width,
          height: 640,
          textScale: scale,
        );
        await scrollToStrip(tester);
        await tester.ensureVisible(find.text('Current Film'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Unsaved Film'),
          200,
          scrollable: find
              .byWidgetPredicate(
                (widget) =>
                    widget is Scrollable && widget.axis == Axis.horizontal,
              )
              .first,
        );
        expect(find.text('Unsaved Film'), findsOneWidget);
      });
    });
  }
}

class _Slow extends FakeRadarr {
  _Slow(FakeRadarr inner, this.held) {
    movies = inner.movies;
    queue = inner.queue;
    answers.addAll(inner.answers);
  }

  final Completer<void> held;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (request.path == _collectionPath) await held.future;
    return super.send(request);
  }
}
