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
    initialLocation: _main,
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
