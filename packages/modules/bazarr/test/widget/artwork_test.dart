import 'dart:ui' as ui;

import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _main = '/instances/$instanceId/bazarr/subtitles';

const _hint =
    'Posters are not shown: Bazarr gives pictures only to a signed-in web '
    "page, so they need Bazarr's web login to be off.";

class _Failing extends ImageProvider<_Failing> {
  _Failing(this.error);

  final Object error;

  @override
  Future<_Failing> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Failing key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(
        codec: Future.error(error),
        scale: 1,
        debugLabel: 'failing',
      );
}

class _Ready extends ImageProvider<_Ready> {
  _Ready(this.picture);

  final ui.Image picture;

  @override
  Future<_Ready> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Ready key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(
        SynchronousFuture(ImageInfo(image: picture.clone())),
      );
}

Future<ImageProvider<Object>? Function(MediaImage)> _drawing(
  WidgetTester tester,
) async {
  final picture = (await tester.runAsync(
    () => createTestImage(width: 40, height: 60),
  ))!;
  return (image) => _Ready(picture);
}

ImageProvider<Object>? _refused(MediaImage image) =>
    _Failing(const ArtworkException('AuthFailed', refused: true));

ImageProvider<Object>? _missing(MediaImage image) =>
    _Failing(const ArtworkException('NotFound', gone: true));

Map<String, Object?> _seriesAs(int id) {
  final record = {...records('series_artwork').single};
  record['sonarrSeriesId'] = id;
  record['poster'] = '/images/series/MediaCover/$id/poster-250.jpg';
  return {
    'data': [record],
    'total': 1,
  };
}

FakeBazarr _server({bool series = false, bool wanted = false}) {
  final server = FakeBazarr();
  if (series) {
    server.routes['GET series'] = jsonAnswer(fixture('series_artwork'));
  } else {
    server.routes['GET movies'] = jsonAnswer(fixture('movies_artwork'));
  }
  if (wanted) {
    server.routes['GET movies/wanted'] = jsonAnswer(
      fixture('movies_wanted_artwork'),
    );
  }
  return server;
}

Future<Harness> _open(
  WidgetTester tester, {
  required FakeBazarr server,
  required ImageProvider<Object>? Function(MediaImage image)? pictures,
  bool browse = true,
  bool series = false,
  String location = _main,
  Size size = const Size(400, 3000),
  double textScale = 1,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(latest, server);
  harness.artwork.pictures = pictures;
  final module = BazarrModule();
  final router = GoRouter(
    initialLocation: location,
    routes: [
      for (final screen in module.routes())
        GoRoute(
          path: '/instances/:instanceId/${screen.path}',
          builder: (context, state) => screen.builder(
            context,
            harness.context,
            {...state.pathParameters, ...state.uri.queryParameters},
          ),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        theme: theme ?? ArrTheme.light(),
        localizationsDelegates: const [
          BazarrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (browse) {
    await tester.ensureVisible(find.text('Browse'));
    await tester.tap(find.text('Browse'));
    await tester.pumpAndSettle();
    if (series) {
      await tester.tap(find.widgetWithText(ChoiceChip, 'Series'));
      await tester.pumpAndSettle();
    }
  }
  return harness;
}

Finder get _picture => find.byType(RawImage);

void main() {
  screens();
  testWidgets('Browse draws the poster of a movie', (tester) async {
    final harness = await _open(
      tester,
      server: _server(),
      pictures: await _drawing(tester),
    );

    expect(_picture, findsOneWidget);
    expect(find.byType(ArtworkPlaceholder), findsNothing);
    expect(
      harness.artwork.asked.every((image) => image.refusalIsLocal),
      isTrue,
    );
    expect(
      harness.artwork.asked.map((image) => image.instancePath),
      contains('images/movies/MediaCover/9/poster-500.jpg'),
    );
    expect(find.text(_hint), findsNothing);
  });

  testWidgets('Browse draws the poster of a series', (tester) async {
    final harness = await _open(
      tester,
      server: _server(series: true),
      pictures: await _drawing(tester),
      series: true,
    );

    expect(_picture, findsOneWidget);
    expect(
      harness.artwork.asked.map((image) => image.instancePath),
      contains('images/series/MediaCover/7/poster-250.jpg'),
    );
  });

  testWidgets('Wanted draws the poster of a movie from its id', (tester) async {
    final harness = await _open(
      tester,
      server: _server(wanted: true),
      pictures: await _drawing(tester),
      browse: false,
    );

    expect(_picture, findsOneWidget);
    expect(harness.artwork.asked.map((image) => image.instancePath), [
      'images/movies/MediaCover/9/poster-500.jpg',
    ]);
    expect(harness.server.sent, isNot(contains('GET movies')));
  });

  testWidgets('a title with no poster of its own shows the placeholder', (
    tester,
  ) async {
    final server = FakeBazarr();
    await _open(tester, server: server, pictures: await _drawing(tester));

    expect(_picture, findsNothing);
    expect(find.byType(ArtworkPlaceholder), findsWidgets);
    expect(find.text(_hint), findsNothing);
  });

  for (final (name, browse) in [('Browse', true), ('Wanted', false)]) {
    testWidgets('$name shows the placeholder, not an error, when the '
        'picture is gone', (tester) async {
      await _open(
        tester,
        server: _server(wanted: !browse),
        pictures: _missing,
        browse: browse,
      );

      expect(_picture, findsNothing);
      expect(find.byType(ArtworkPlaceholder), findsOneWidget);
      expect(find.text(_hint), findsNothing);
      expect(find.text('Try again'), findsNothing);
      expect(find.textContaining('Missing'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name says why posters are missing once Bazarr refuses and '
        'asks no more', (tester) async {
      final semantics = tester.ensureSemantics();
      final harness = await _open(
        tester,
        server: _server(wanted: !browse),
        pictures: _refused,
        browse: browse,
      );

      expect(find.text(_hint), findsOneWidget);
      expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
      expect(find.byType(ArtworkPlaceholder), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
      expect(tester.takeException(), isNull);
      final asked = harness.artwork.asked.length;

      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();

      expect(harness.artwork.asked, hasLength(asked));
      expect(find.text(_hint), findsOneWidget);
      semantics.dispose();
    });
  }

  testWidgets('the row keeps its words and one spoken label with a poster', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, server: _server(), pictures: await _drawing(tester));

    expect(
      find.bySemanticsLabel(RegExp(r'^Missing: .*Quiet Lantern|^Missing: .*')),
      findsWidgets,
    );
    expect(
      find.bySemanticsLabel(RegExp('poster', caseSensitive: false)),
      findsNothing,
    );
    semantics.dispose();
  });

  for (final (name, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ]) {
    for (final scale in [1.0, 2.0, 3.0]) {
      for (final (board, browse) in [('Browse', true), ('Wanted', false)]) {
        testWidgets('$board with a poster fits 320 dp at $scale x text in the '
            '$name theme', (tester) async {
          final semantics = tester.ensureSemantics();
          await _open(
            tester,
            server: _server(wanted: !browse),
            pictures: await _drawing(tester),
            browse: browse,
            size: const Size(320, 640),
            textScale: scale,
            theme: theme,
          );

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          expectTextFits(find.byType(Text));
          expect(tester.takeException(), isNull);
          semantics.dispose();
        });
      }
    }
  }

  testWidgets('the hint fits 320 dp at 300% text', (tester) async {
    await _open(
      tester,
      server: _server(),
      pictures: _refused,
      size: const Size(320, 3000),
      textScale: 3,
    );

    expect(find.text(_hint), findsOneWidget);
    expectTextFits(find.byType(Text));
    expect(tester.takeException(), isNull);
  });
}

const _movieScreen = '$_main/movies/9';
const _seriesScreen = '$_main/series/7';
const _episodeScreen = '$_main/series/1/episodes/2';

FakeBazarr _screenServer(String screen, {Object? series, Object? movies}) {
  final server = FakeBazarr();
  server.routes['GET movies'] = jsonAnswer(movies ?? fixture('movies_artwork'));
  server.routes['GET series'] = jsonAnswer(
    series ??
        (screen == _episodeScreen ? _seriesAs(1) : fixture('series_artwork')),
  );
  return server;
}

String _pathOf(String screen) => switch (screen) {
  _movieScreen => 'images/movies/MediaCover/9/poster-500.jpg',
  _seriesScreen => 'images/series/MediaCover/7/poster-250.jpg',
  _ => 'images/series/MediaCover/1/poster-250.jpg',
};

Future<Harness> _screen(
  WidgetTester tester,
  String screen, {
  required ImageProvider<Object>? Function(MediaImage image)? pictures,
  Object? series,
  Object? movies,
  Size size = const Size(400, 3000),
  double textScale = 1,
  ThemeData? theme,
}) => _open(
  tester,
  server: _screenServer(screen, series: series, movies: movies),
  pictures: pictures,
  browse: false,
  location: screen,
  size: size,
  textScale: textScale,
  theme: theme,
);

void screens() {
  final names = {
    _movieScreen: 'the movie screen',
    _seriesScreen: 'the series screen',
    _episodeScreen: 'the episode screen',
  };
  for (final screen in names.keys) {
    final name = names[screen]!;

    testWidgets('$name draws the poster of its title', (tester) async {
      final harness = await _screen(
        tester,
        screen,
        pictures: await _drawing(tester),
      );

      expect(_picture, findsOneWidget);
      expect(find.byType(ArtworkPlaceholder), findsNothing);
      expect(harness.artwork.asked.map((image) => image.instancePath).toSet(), {
        _pathOf(screen),
      });
      expect(
        harness.artwork.asked.every((image) => image.refusalIsLocal),
        isTrue,
      );
      expect(
        harness.artwork.asked.every((image) => image.remoteUrl == null),
        isTrue,
      );
      expect(find.text(_hint), findsNothing);
    });

    testWidgets('$name shows the placeholder, no banner, when the picture is '
        'gone', (tester) async {
      await _screen(tester, screen, pictures: _missing);

      expect(_picture, findsNothing);
      expect(find.byType(ArtworkPlaceholder), findsOneWidget);
      expect(find.text(_hint), findsNothing);
      expect(find.text('Try again'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name shows the placeholder when the picture fails', (
      tester,
    ) async {
      await _screen(
        tester,
        screen,
        pictures: (image) => _Failing(StateError('broken')),
      );

      expect(_picture, findsNothing);
      expect(find.byType(ArtworkPlaceholder), findsOneWidget);
      expect(find.text(_hint), findsNothing);
      expect(find.text('Try again'), findsNothing);
    });

    testWidgets('$name shows the placeholder when there is no loader answer', (
      tester,
    ) async {
      await _screen(tester, screen, pictures: null);

      expect(_picture, findsNothing);
      expect(find.byType(ArtworkPlaceholder), findsOneWidget);
      expect(find.text(_hint), findsNothing);
    });

    testWidgets('$name says why once Bazarr refuses and asks no more', (
      tester,
    ) async {
      final harness = await _screen(tester, screen, pictures: _refused);

      expect(find.text(_hint), findsOneWidget);
      expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
      expect(find.byType(ArtworkPlaceholder), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
      final asked = harness.artwork.asked.length;

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(harness.artwork.asked, hasLength(asked));
      expect(find.text(_hint), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name speaks no poster label', (tester) async {
      final semantics = tester.ensureSemantics();
      await _screen(tester, screen, pictures: await _drawing(tester));

      expect(
        find.bySemanticsLabel(RegExp('poster', caseSensitive: false)),
        findsNothing,
      );
      semantics.dispose();
    });
  }

  for (final (screen, record, wrongPosters) in [
    (
      _movieScreen,
      'movies_artwork',
      {
        'another kind': '/images/series/MediaCover/9/poster-250.jpg',
        'another id': '/images/movies/MediaCover/8/poster-500.jpg',
        'a host': 'http://evil.test/images/movies/MediaCover/9/poster-500.jpg',
      },
    ),
    (
      _seriesScreen,
      'series_artwork',
      {
        'another kind': '/images/movies/MediaCover/7/poster-500.jpg',
        'another id': '/images/series/MediaCover/8/poster-250.jpg',
        'a host': 'http://evil.test/images/series/MediaCover/7/poster-250.jpg',
      },
    ),
  ]) {
    for (final MapEntry(key: what, value: poster) in wrongPosters.entries) {
      testWidgets('${names[screen]} asks for no poster of $what', (
        tester,
      ) async {
        final data = {...records(record).single};
        data['poster'] = poster;
        final wrong = {
          'data': [data],
          'total': 1,
        };
        final harness = await _screen(
          tester,
          screen,
          pictures: await _drawing(tester),
          series: screen == _movieScreen ? null : wrong,
          movies: screen == _movieScreen ? wrong : null,
        );

        expect(harness.artwork.asked, isEmpty);
        expect(_picture, findsNothing);
        expect(find.byType(ArtworkPlaceholder), findsOneWidget);
      });
    }
  }

  for (final (name, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ]) {
    for (final scale in [1.0, 2.0, 3.0]) {
      for (final screen in [_movieScreen, _seriesScreen, _episodeScreen]) {
        for (final (state, drawn) in [
          ('a poster', true),
          ('a refusal', false),
        ]) {
          testWidgets('${names[screen]} with $state fits 320 dp at $scale x '
              'text in the $name theme', (tester) async {
            final semantics = tester.ensureSemantics();
            await _screen(
              tester,
              screen,
              pictures: drawn ? await _drawing(tester) : _refused,
              size: const Size(320, 640),
              textScale: scale,
              theme: theme,
            );

            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(tester, meetsGuideline(textContrastGuideline));
            expectTextFits(find.byType(Text));
            expect(tester.takeException(), isNull);
            semantics.dispose();
          });
        }
      }
    }
  }
}
