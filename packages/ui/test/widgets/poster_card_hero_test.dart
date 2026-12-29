import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

class _Pictures implements ArtworkLoader {
  _Pictures({this.shown = true});

  final bool shown;

  final asked = <MediaImage>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    return shown ? MemoryImage(_pixel) : null;
  }
}

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

const _poster = MediaImage(type: MediaImageType.poster);

const _arrived = Key('arrived');

const _tag = ('title-poster', 603);

class _Card extends StatelessWidget {
  const _Card({
    required this.title,
    required this.artwork,
    this.tag = _tag,
    this.images = const [_poster],
    this.onTap,
  });

  final String title;

  final ArtworkLoader? artwork;

  final Object? tag;

  final List<MediaImage> images;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => PosterCard(
    kind: MediaKind.movie,
    images: images,
    artwork: artwork,
    title: title,
    width: 104,
    heroTag: tag,
    onTap:
        onTap ??
        () => unawaited(
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(
                body: Hero(
                  tag: _tag,
                  child: SizedBox(key: _arrived, width: 200, height: 300),
                ),
              ),
            ),
          ),
        ),
  );
}

Widget _app(
  Widget body, {
  bool reduced = false,
  double scale = 1,
  ThemeData? theme,
}) => MaterialApp(
  theme: theme ?? ArrTheme.light(),
  localizationsDelegates: uiLocalizationsDelegates,
  supportedLocales: UiLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      disableAnimations: reduced,
      textScaler: TextScaler.linear(scale),
    ),
    child: child!,
  ),
  home: Scaffold(body: body),
);

Future<void> _tap(WidgetTester tester, String title) async {
  await tester.tap(find.widgetWithText(PosterCard, title).first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Finder _picture() => find.descendant(
  of: find.byType(PosterCard).first,
  matching: find.byType(ArtworkPoster),
);

Widget _wall(ArtworkLoader? artwork, {List<MediaImage>? images}) => Row(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    _Card(
      title: 'The Matrix',
      artwork: artwork,
      images: images ?? const [_poster],
    ),
    const SizedBox(width: 8),
    _Card(
      title: 'The Matrix',
      artwork: artwork,
      images: images ?? const [_poster],
    ),
  ],
);

void main() {
  testWidgets('no poster is a Hero until it is tapped', (tester) async {
    await tester.pumpWidget(_app(_wall(_Pictures())));
    expect(find.byType(Hero), findsNothing);
  });

  testWidgets('a long press never arms the poster as a Hero', (tester) async {
    var pressed = 0;
    await tester.pumpWidget(
      _app(
        PosterCard(
          kind: MediaKind.movie,
          images: const [_poster],
          artwork: _Pictures(),
          title: 'The Matrix',
          width: 104,
          heroTag: _tag,
          onTap: () {},
          onLongPress: () => pressed++,
        ),
      ),
    );

    await tester.longPress(find.byType(PosterCard));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(pressed, 1);
    expect(find.byType(Hero), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keyboard focus never arms the poster as a Hero', (tester) async {
    await tester.pumpWidget(_app(_wall(_Pictures())));

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(find.byKey(PosterCard.focusRingKey), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(PosterCard.focusRingKey), findsOneWidget);
    expect(find.byType(Hero), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tapped poster flies to the page and back', (tester) async {
    await tester.pumpWidget(_app(_wall(_Pictures())));

    await _tap(tester, 'The Matrix');
    expect(tester.takeException(), isNull);
    expect(_picture(), findsNothing);
    expect(find.byType(Hero), findsNWidgets(2));

    await tester.pumpAndSettle();
    expect(find.byKey(_arrived), findsOneWidget);

    Navigator.of(tester.element(find.byKey(_arrived))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(_picture(), findsNothing);

    await tester.pumpAndSettle();
    expect(find.byType(Hero), findsNothing);
    expect(_picture(), findsOneWidget);
  });

  testWidgets('the same title twice on one screen never shares a tag', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_wall(_Pictures())));

    for (var round = 0; round < 2; round++) {
      await tester.tap(find.byType(PosterCard).at(round));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(Hero), findsNWidgets(2));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byKey(_arrived))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(Hero), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('arming a second poster lets go of the first', (tester) async {
    await tester.pumpWidget(
      _app(
        Row(
          children: [
            _Card(title: 'One', artwork: _Pictures(), onTap: () {}),
            _Card(title: 'Two', artwork: _Pictures(), onTap: () {}),
          ],
        ),
      ),
    );

    await tester.tap(find.byType(PosterCard).at(0));
    await tester.pump();
    expect(find.byType(Hero), findsOneWidget);
    await tester.tap(find.byType(PosterCard).at(1));
    await tester.pump();
    expect(find.byType(Hero), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion keeps the poster out of any flight', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_wall(_Pictures()), reduced: true));

    await _tap(tester, 'The Matrix');
    expect(find.byType(Hero), findsOneWidget);
    expect(_picture(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with artwork off there is no picture to fly', (tester) async {
    final off = _Pictures(shown: false);
    await tester.pumpWidget(_app(_wall(off)));

    await _tap(tester, 'The Matrix');
    expect(find.byType(Hero), findsOneWidget);
    expect(_picture(), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with no loader at all the tile is typographic and still', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_wall(null)));

    await _tap(tester, 'The Matrix');
    expect(find.byType(Hero), findsOneWidget);
    expect(_picture(), findsOneWidget);
  });

  testWidgets('a poster with no picture of its own is typographic and still', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_wall(_Pictures(), images: const [])));

    await _tap(tester, 'The Matrix');
    expect(find.byType(Hero), findsOneWidget);
    expect(_picture(), findsOneWidget);
  });

  testWidgets('a poster given no tag never flies', (tester) async {
    await tester.pumpWidget(
      _app(_Card(title: 'Solo', artwork: _Pictures(), tag: null)),
    );

    await _tap(tester, 'Solo');
    expect(find.byType(Hero), findsOneWidget);
    expect(_picture(), findsOneWidget);
  });

  testWidgets('the tap target stays 48 dp or more', (tester) async {
    await tester.pumpWidget(_app(_wall(_Pictures())));
    final size = tester.getSize(find.byType(InkWell).first);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    await _tap(tester, 'The Matrix');
    final armed = tester.getSize(find.byType(InkWell).first);
    expect(armed, size);
  });

  final themes = {
    'light': ArrTheme.light(),
    'dark': ArrTheme.dark(),
    'true black': ArrTheme.dark(trueBlack: true),
  };
  for (final MapEntry(key: name, value: theme) in themes.entries) {
    for (var scale = 1.0; scale <= 3.0; scale += 0.5) {
      testWidgets('flies at 320 dp, $scale times text, $name', (tester) async {
        useScreenSize(tester, narrowWidth);
        await tester.pumpWidget(
          _app(
            Align(
              alignment: Alignment.topLeft,
              child: _Card(
                title: 'A very long title that wraps over many lines',
                artwork: _Pictures(),
              ),
            ),
            scale: scale,
            theme: theme,
          ),
        );
        await tester.tap(find.byType(PosterCard));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        expect(_picture(), findsNothing);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
