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

enum _Look { light, dark, trueBlack }

ThemeData _theme(_Look look) => switch (look) {
  _Look.light => ArrTheme.light(),
  _Look.dark => ArrTheme.dark(),
  _Look.trueBlack => ArrTheme.dark(trueBlack: true),
};

Future<Harness> _open(
  WidgetTester tester, {
  required ImageProvider<Object>? Function(MediaImage image)? pictures,
  String location = _main,
  FakeBazarr? server,
  Size size = const Size(400, 3000),
  double textScale = 1,
  _Look look = _Look.light,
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
    DayClockScope(
      now: () => DateTime(2026, 12, 17, 12),
      child: ProviderScope(
        child: MaterialApp.router(
          theme: _theme(look),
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
    ),
  );
  await tester.pumpAndSettle();
  return harness;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<Harness> _tab(
  WidgetTester tester,
  String tab, {
  required ImageProvider<Object>? Function(MediaImage image)? pictures,
  bool episodes = false,
  FakeBazarr? server,
  Size size = const Size(400, 3000),
  double textScale = 1,
  _Look look = _Look.light,
}) async {
  final harness = await _open(
    tester,
    pictures: pictures,
    server: server,
    size: size,
    textScale: textScale,
    look: look,
  );
  harness.artwork.asked.clear();
  await _tap(tester, find.text(tab));
  if (episodes) {
    harness.artwork.asked.clear();
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Episodes'));
  }
  return harness;
}

Set<String?> _paths(Harness harness) =>
    harness.artwork.asked.map((image) => image.instancePath).toSet();

Finder get _picture => find.byType(RawImage);

Finder get _tiles => find.byType(ListTile);

void main() {
  for (final (tab, expected) in [
    (
      'History',
      {
        'images/movies/MediaCover/1/poster-500.jpg',
        'images/movies/MediaCover/2/poster-500.jpg',
      },
    ),
    ('Blacklist', {'images/movies/MediaCover/1/poster-500.jpg'}),
  ]) {
    testWidgets('$tab rows of movies draw the poster from their id', (
      tester,
    ) async {
      final harness = await _tab(tester, tab, pictures: await _drawing(tester));

      expect(_picture, findsNWidgets(_tiles.evaluate().length));
      expect(find.byType(ArtworkPlaceholder), findsNothing);
      expect(_paths(harness), expected);
      expect(
        harness.artwork.asked.every((image) => image.refusalIsLocal),
        isTrue,
      );
      expect(
        harness.artwork.asked.every((image) => image.remoteUrl == null),
        isTrue,
      );
      expect(
        harness.server.sent.where((sent) => sent == 'GET movies'),
        isEmpty,
      );
      expect(find.text(_hint), findsNothing);
    });

    testWidgets('$tab rows of episodes draw the poster of the series', (
      tester,
    ) async {
      final harness = await _tab(
        tester,
        tab,
        pictures: await _drawing(tester),
        episodes: true,
      );

      expect(_picture, findsNWidgets(_tiles.evaluate().length));
      expect(
        _paths(harness).where((path) => path!.startsWith('images/series/')),
        {'images/series/MediaCover/1/poster-250.jpg'},
      );
      expect(
        harness.server.sent.where((sent) => sent == 'GET series'),
        isEmpty,
      );
    });

    for (final episodes in [false, true]) {
      final kind = episodes ? 'episode' : 'movie';

      testWidgets('$tab $kind rows show the placeholder, not an error, when '
          'the picture is gone', (tester) async {
        await _tab(tester, tab, pictures: _missing, episodes: episodes);

        expect(_picture, findsNothing);
        expect(
          find.byType(ArtworkPlaceholder),
          findsNWidgets(_tiles.evaluate().length),
        );
        expect(find.text(_hint), findsNothing);
        expect(find.text('Try again'), findsNothing);
        expect(_tiles, findsWidgets);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$tab $kind rows show the placeholder when the picture '
          'fails', (tester) async {
        await _tab(
          tester,
          tab,
          pictures: (image) => _Failing(StateError('broken')),
          episodes: episodes,
        );

        expect(_picture, findsNothing);
        expect(
          find.byType(ArtworkPlaceholder),
          findsNWidgets(_tiles.evaluate().length),
        );
        expect(find.text(_hint), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$tab $kind rows with the artwork off show the placeholder '
          'and draw nothing', (tester) async {
        final harness = await _tab(
          tester,
          tab,
          pictures: null,
          episodes: episodes,
        );

        expect(_picture, findsNothing);
        expect(
          find.byType(ArtworkPlaceholder),
          findsNWidgets(_tiles.evaluate().length),
        );
        expect(find.text(_hint), findsNothing);
        expect(
          _paths(harness).length,
          lessThanOrEqualTo(_tiles.evaluate().length),
        );
      });

      testWidgets('$tab $kind rows say why once Bazarr refuses and ask no '
          'more', (tester) async {
        final harness = await _tab(
          tester,
          tab,
          pictures: _refused,
          episodes: episodes,
        );

        expect(find.text(_hint), findsOneWidget);
        expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
        expect(
          find.byType(ArtworkPlaceholder),
          findsNWidgets(_tiles.evaluate().length),
        );
        expect(find.text('Try again'), findsNothing);
        expect(tester.takeException(), isNull);
        final asked = harness.artwork.asked.length;

        await _tap(tester, find.text('Refresh'));

        expect(harness.artwork.asked, hasLength(asked));
        expect(find.text(_hint), findsOneWidget);
      });
    }

    testWidgets('$tab keeps one spoken label and no poster label', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _tab(tester, tab, pictures: await _drawing(tester));

      expect(
        find.bySemanticsLabel(RegExp('poster', caseSensitive: false)),
        findsNothing,
      );
      expect(
        find.bySemanticsLabel(
          RegExp(tab == 'History' ? 'Downloaded' : 'redacted-1'),
        ),
        findsWidgets,
      );
      semantics.dispose();
    });

    testWidgets('$tab rows stay tappable with a failed poster', (tester) async {
      await _tab(tester, tab, pictures: _missing);

      await tester.tap(_tiles.first);
      await tester.pumpAndSettle();

      expect(find.text('Recent history'), findsOneWidget);
    });

    testWidgets('$tab builds and asks for the posters of the rows near the '
        'screen only', (tester) async {
      final base = records('movies_history').first;
      final blacklist = records('movies_blacklist').first;
      final server = FakeBazarr();
      final data = [
        for (var id = 1; id <= 60; id++)
          {...(tab == 'History' ? base : blacklist), 'radarrId': id},
      ];
      server.routes[tab == 'History'
          ? 'GET movies/history'
          : 'GET movies/blacklist'] = jsonAnswer({
        'data': data,
        'total': data.length,
      });
      final harness = await _tab(
        tester,
        tab,
        pictures: await _drawing(tester),
        server: server,
        size: const Size(400, 1600),
      );

      final built = find
          .byType(ListTile, skipOffstage: false)
          .evaluate()
          .length;
      expect(built, greaterThan(0));
      expect(built, lessThan(40));
      expect(_paths(harness).length, lessThan(40));
    });
  }

  testWidgets('the history on a title screen carries no poster of its own', (
    tester,
  ) async {
    final server = FakeBazarr();
    server.routes['GET movies'] = jsonAnswer(fixture('movies_artwork'));
    server.routes['GET movies/history'] = jsonAnswer({
      'data': [
        for (final record in records('movies_history'))
          {...record, 'radarrId': 9},
      ],
      'total': 5,
    });
    final harness = await _open(
      tester,
      pictures: await _drawing(tester),
      server: server,
      location: '$_main/movies/9',
    );

    expect(find.text('Recent history'), findsOneWidget);
    expect(_tiles, findsWidgets);
    expect(_picture, findsOneWidget);
    expect(_paths(harness), {'images/movies/MediaCover/9/poster-500.jpg'});
  });

  for (final look in _Look.values) {
    for (final tab in ['History', 'Blacklist']) {
      for (final episodes in [false, true]) {
        testWidgets('$tab ${episodes ? 'episode' : 'movie'} rows with a poster '
            'fit 320 dp from 1.0 to 3.0 times text, ${look.name}', (
          tester,
        ) async {
          for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
            final semantics = tester.ensureSemantics();
            await _tab(
              tester,
              tab,
              pictures: await _drawing(tester),
              episodes: episodes,
              size: const Size(320, 640),
              textScale: scale,
              look: look,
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
            expect(tester.takeException(), isNull, reason: 'scale $scale');
            semantics.dispose();
          }
        });
      }
    }

    testWidgets('the refusal note fits 320 dp at 300% text, ${look.name}', (
      tester,
    ) async {
      await _tab(
        tester,
        'History',
        pictures: _refused,
        size: const Size(320, 3000),
        textScale: 3,
        look: look,
      );

      expect(find.text(_hint), findsOneWidget);
      expectTextFits(find.byType(Text));
      expect(tester.takeException(), isNull);
    });
  }
}
