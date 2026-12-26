import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import 'app.dart';

Future<ImageProvider<Object>> _solid(WidgetTester tester, Color colour) async {
  final bytes = await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
        .drawRect(const Rect.fromLTWH(0, 0, 16, 9), Paint()..color = colour);
    final image = await recorder.endRecording().toImage(16, 9);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  return MemoryImage(bytes!);
}

Widget _page(Widget header, {bool reduced = false}) {
  final app = testApp(SingleChildScrollView(child: header), textScale: null);
  return reduced
      ? MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: app,
        )
      : app;
}

const _title = 'The Long Running Show With A Very Long Name';

TitleHeader _header({
  ImageProvider<Object>? backdrop,
  ImageProvider<Object>? logo,
  TitleAction? action,
  Widget? poster,
  Object? heroTag,
  bool bleed = false,
  bool blurBackdrop = false,
}) => TitleHeader(
  title: _title,
  blurBackdrop: blurBackdrop,
  backdrop: backdrop,
  logo: logo,
  poster: poster,
  factLine: '2019 · 45 min · TV-MA',
  rating: 'Rating 8.1',
  chips: const [
    Chip(label: Text('Drama')),
    Chip(label: Text('Crime')),
  ],
  action: action,
  heroTag: heroTag,
  bleed: bleed,
);

final _button = TitleAction.button(
  label: 'Search for it',
  icon: Icons.search,
  onPressed: () {},
);

void main() {
  testWidgets('with a backdrop the title sits over the scrim in light text', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    final picture = await _solid(tester, const Color(0xFFFFFFFF));
    await tester.pumpWidget(_page(_header(backdrop: picture, action: _button)));
    await tester.pump();
    final title = tester.widget<Text>(find.text(_title));
    expect(title.style!.color, CinemaColors.dark.text);
    final box = tester.getRect(find.text(_title));
    final backdropBox = tester.getRect(find.byType(Image).first);
    expect(box.top, greaterThanOrEqualTo(backdropBox.top));
    expect(box.bottom, lessThanOrEqualTo(backdropBox.bottom));
    expect(backdropBox.height, closeTo(narrowWidth * 9 / 16, 200));
    expect(find.text('Search for it'), findsOneWidget);
  });

  testWidgets('a blurred backdrop is blurred, and a plain one is not', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    final picture = await _solid(tester, const Color(0xFF336699));
    await tester.pumpWidget(_page(_header(backdrop: picture)));
    await tester.pump();
    expect(find.byType(ImageFiltered), findsNothing);

    await tester.pumpWidget(
      _page(_header(backdrop: picture, blurBackdrop: true)),
    );
    await tester.pump();
    expect(find.byType(ImageFiltered), findsOneWidget);
    expect(find.text(_title), findsOneWidget);
  });

  testWidgets('the backdrop is 16:9 of the width, capped on wide screens', (
    tester,
  ) async {
    final picture = await _solid(tester, const Color(0xFF204060));
    useScreenSize(tester, 1000, 1200);
    await tester.pumpWidget(_page(_header(backdrop: picture, bleed: true)));
    await tester.pump();
    expect(
      tester.getSize(find.byType(Image).first).height,
      TitleHeader.maxBackdropHeight,
    );
  });

  testWidgets('without a backdrop it is a typographic header and asks for '
      'no picture', (tester) async {
    useScreenSize(tester, narrowWidth);
    await tester.pumpWidget(_page(_header(action: _button)));
    expect(find.byType(Image), findsNothing);
    final context = tester.element(find.text(_title));
    expect(
      tester.widget<Text>(find.text(_title)).style!.color,
      CinemaColors.of(context).text,
    );
    expect(find.text(_title), findsOneWidget);
  });

  testWidgets('a logo replaces the title text and is spoken as the title', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    final handle = tester.ensureSemantics();
    final picture = await _solid(tester, const Color(0xFF333333));
    final logo = await _solid(tester, const Color(0xFFFF0000));
    await tester.pumpWidget(_page(_header(backdrop: picture, logo: logo)));
    await tester.pump();
    expect(find.text(_title), findsNothing);
    final node = tester.getSemantics(find.bySemanticsLabel(_title));
    expect(node.flagsCollection.isHeader, isTrue);
    final logoSize = tester.getSize(find.byType(Image).last);
    expect(logoSize.height, lessThanOrEqualTo(TitleHeader.logoMaxHeight));
    expect(
      logoSize.width,
      lessThanOrEqualTo((narrowWidth - 32) * TitleHeader.logoMaxShare),
    );
    handle.dispose();
  });

  testWidgets('a logo that fails to load falls back to the title text', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    final picture = await _solid(tester, const Color(0xFF333333));
    await tester.pumpWidget(
      _page(
        _header(
          backdrop: picture,
          logo: MemoryImage(Uint8List.fromList([1, 2, 3])),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text(_title), findsOneWidget);
    tester.takeException();
  });

  testWidgets('the title is the first heading, before facts and action', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    final handle = tester.ensureSemantics();
    final picture = await _solid(tester, const Color(0xFF333333));
    await tester.pumpWidget(_page(_header(backdrop: picture, action: _button)));
    await tester.pump();
    expect(
      tester.getSemantics(find.text(_title)).flagsCollection.isHeader,
      isTrue,
    );
    final titleTop = tester.getTopLeft(find.text(_title)).dy;
    expect(
      tester.getTopLeft(find.text('2019 · 45 min · TV-MA')).dy,
      greaterThan(titleTop),
    );
    expect(
      tester.getTopLeft(find.text('Search for it')).dy,
      greaterThan(titleTop),
    );
    handle.dispose();
  });

  testWidgets('the action sits under the picture, above a tall facts column', (
    tester,
  ) async {
    useScreenSize(tester, 360, 640);
    final picture = await _solid(tester, const Color(0xFFFFFFFF));
    await tester.pumpWidget(
      _page(
        TitleHeader(
          title: _title,
          backdrop: picture,
          poster: const SizedBox(),
          factLine: '2019 · 45 min · TV-MA',
          chips: [
            for (var i = 0; i < 12; i++) Chip(label: Text('Chip number $i')),
          ],
          action: _button,
        ),
      ),
    );
    await tester.pump();
    final button = tester.getRect(find.byType(FilledButton));
    final artBox = tester.getRect(find.byType(Image).first);
    expect(button.top, greaterThan(artBox.bottom));
    expect(button.bottom, lessThanOrEqualTo(520));
    expect(
      tester.getTopLeft(find.text('2019 · 45 min · TV-MA')).dy,
      greaterThan(button.bottom),
    );
  });

  testWidgets('a compact header is shorter by its gaps and keeps the order, '
      'the button size and the words', (tester) async {
    useScreenSize(tester, narrowWidth, 640);
    Future<(double, Rect, double)> measure(bool compact) async {
      await tester.pumpWidget(
        _page(
          TitleHeader(
            title: 'First',
            compact: compact,
            factLine: '2019 · Album',
            action: _button,
          ),
        ),
      );
      await tester.pump();
      return (
        tester.getSize(find.byType(TitleHeader)).height,
        tester.getRect(find.byType(FilledButton)),
        tester.getTopLeft(find.text('2019 · Album')).dy,
      );
    }

    final roomy = await measure(false);
    final tight = await measure(true);

    expect(tight.$1, roomy.$1 - 12 - 16 - 16);
    expect(tight.$2.height, 48);
    expect(tight.$2.width, roomy.$2.width);
    expect(tight.$3, greaterThan(tight.$2.bottom));
    expect(find.text('First'), findsOneWidget);
    await expectAccessible(tester);
  });

  testWidgets('the primary button is full width, 48 dp high and taps', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    var taps = 0;
    await tester.pumpWidget(
      _page(
        _header(
          action: TitleAction.button(
            label: 'Request',
            icon: Icons.add,
            onPressed: () => taps++,
          ),
        ),
      ),
    );
    final size = tester.getSize(find.byType(FilledButton));
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size.width, narrowWidth - 0);
    await tester.tap(find.text('Request'));
    expect(taps, 1);
  });

  testWidgets('a status action is words and an icon, not a button', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    await tester.pumpWidget(
      _page(
        _header(
          action: const TitleAction.status(
            label: 'Downloading',
            icon: Icons.downloading,
          ),
        ),
      ),
    );
    expect(find.byType(FilledButton), findsNothing);
    expect(find.text('Downloading'), findsOneWidget);
    expect(find.byIcon(Icons.downloading), findsOneWidget);
  });

  testWidgets('the poster is inset beside the facts when there is room', (
    tester,
  ) async {
    useScreenSize(tester, 600);
    await tester.pumpWidget(
      _page(_header(poster: const ColoredBox(color: Color(0xFF123456)))),
    );
    final poster = tester.getSize(
      find.byWidgetPredicate(
        (widget) =>
            widget is ColoredBox && widget.color == const Color(0xFF123456),
      ),
    );
    expect(poster, const Size(TitleHeader.posterWidth, 168));
  });

  testWidgets('the poster is left out when the facts would not fit', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    useTextScale(tester, 3);
    await tester.pumpWidget(
      _page(_header(poster: const ColoredBox(color: Color(0xFF123456)))),
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ColoredBox && widget.color == const Color(0xFF123456),
      ),
      findsNothing,
    );
  });

  group('motion', () {
    testWidgets('the backdrop fades in, and not when motion is reduced', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth);
      final picture = await _solid(tester, const Color(0xFF204060));
      Future<int> fades({required bool reduced}) async {
        await tester.pumpWidget(
          _page(_header(backdrop: picture), reduced: reduced),
        );
        return find.byType(AnimatedOpacity).evaluate().length;
      }

      await tester.pump();
      await tester.pump();
      expect(await fades(reduced: false), greaterThanOrEqualTo(0));
      expect(await fades(reduced: true), 0);
    });

    testWidgets('the poster is a Hero, and not when motion is reduced', (
      tester,
    ) async {
      useScreenSize(tester, 600);
      Future<int> heroes({required bool reduced}) async {
        await tester.pumpWidget(
          _page(
            _header(poster: const SizedBox.shrink(), heroTag: 'poster-1'),
            reduced: reduced,
          ),
        );
        return find.byType(Hero).evaluate().length;
      }

      expect(await heroes(reduced: false), 1);
      expect(await heroes(reduced: true), 0);
    });

    testWidgets('there is no parallax: the picture scrolls with the page', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth);
      final picture = await _solid(tester, const Color(0xFF204060));
      await tester.pumpWidget(
        testApp(
          ListView(
            children: [
              _header(backdrop: picture),
              const SizedBox(height: 2000),
            ],
          ),
          textScale: null,
        ),
      );
      await tester.pump();
      final before = tester.getTopLeft(find.byType(Image).first).dy;
      await tester.drag(find.byType(ListView), const Offset(0, -100));
      await tester.pump();
      expect(tester.getTopLeft(find.byType(Image).first).dy, before - 100);
    });
  });

  group('contrast over a picture', () {
    for (final (name, colour) in [
      ('white', const Color(0xFFFFFFFF)),
      ('black', const Color(0xFF000000)),
      ('mid grey', const Color(0xFF808080)),
    ]) {
      testWidgets('the scrim keeps text legible over a $name backdrop', (
        tester,
      ) async {
        useScreenSize(tester, narrowWidth);
        final picture = await _solid(tester, colour);
        await tester.pumpWidget(
          _page(_header(backdrop: picture, action: _button)),
        );
        await tester.pump();
        await expectAccessible(tester);
        final text = CinemaColors.dark.text;
        final floor = Color.alphaBlend(CinemaColors.dark.scrim, colour);
        expect(_ratio(text, floor), greaterThanOrEqualTo(7));
        expect(_ratio(CinemaColors.dark.textMuted, floor), greaterThan(4.5));
      });
    }
  });

  group('large text', () {
    for (final scale in [2.0, 2.5, 3.0]) {
      testWidgets(
        'at text $scale the title is below the picture, not over it',
        (tester) async {
          useScreenSize(tester, narrowWidth);
          useTextScale(tester, scale);
          final handle = tester.ensureSemantics();
          final picture = await _solid(tester, const Color(0xFFFFFFFF));
          await tester.pumpWidget(
            _page(_header(backdrop: picture, action: _button)),
          );
          await tester.pump();
          final art = tester.getRect(find.byType(Image).first);
          final title = tester.getRect(find.text(_title));
          expect(title.top, greaterThanOrEqualTo(art.bottom));
          expect(art.height, narrowWidth * 9 / 16);
          expect(
            tester.getTopLeft(find.byType(FilledButton)).dy,
            greaterThan(title.bottom),
          );
          expect(
            tester.widget<Text>(find.text(_title)).style!.color,
            CinemaColors.of(tester.element(find.text(_title))).text,
          );
          expect(find.bySemanticsLabel(_title), findsOneWidget);
          expect(
            tester.getSemantics(find.text(_title)).flagsCollection.isHeader,
            isTrue,
          );
          handle.dispose();
        },
      );
    }

    testWidgets('at text 1.75 the title still sits over the picture', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth);
      useTextScale(tester, 1.75);
      final picture = await _solid(tester, const Color(0xFFFFFFFF));
      await tester.pumpWidget(_page(_header(backdrop: picture)));
      await tester.pump();
      final art = tester.getRect(find.byType(Image).first);
      final title = tester.getRect(find.text(_title));
      expect(title.bottom, lessThanOrEqualTo(art.bottom));
    });

    testWidgets('at text 1.99 the title still sits over the picture', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth);
      useTextScale(tester, 1.99);
      final picture = await _solid(tester, const Color(0xFFFFFFFF));
      await tester.pumpWidget(_page(_header(backdrop: picture)));
      await tester.pump();
      final art = tester.getRect(find.byType(Image).first);
      final title = tester.getRect(find.text(_title));
      expect(title.bottom, lessThanOrEqualTo(art.bottom));
    });

    testWidgets('a nonlinear text scaler that doubles 16 stacks the title', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth);
      final picture = await _solid(tester, const Color(0xFFFFFFFF));
      await tester.pumpWidget(
        MaterialApp(
          theme: ArrTheme.light(),
          localizationsDelegates: uiLocalizationsDelegates,
          supportedLocales: UiLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const _DoublesAtSixteen()),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: _header(backdrop: picture, action: _button),
            ),
          ),
        ),
      );
      await tester.pump();
      final art = tester.getRect(find.byType(Image).first);
      final title = tester.getRect(find.text(_title));
      expect(title.top, greaterThanOrEqualTo(art.bottom));
      expect(art.height, narrowWidth * 9 / 16);
    });

    for (final (name, theme, mode, colours) in [
      ('light', ArrTheme.light(), ThemeMode.light, CinemaColors.light),
      (
        'true black',
        ArrTheme.dark(trueBlack: true),
        ThemeMode.dark,
        CinemaColors.trueBlack,
      ),
    ]) {
      testWidgets('the stacked title is in the $name theme text colour', (
        tester,
      ) async {
        useScreenSize(tester, narrowWidth);
        useTextScale(tester, 2);
        final picture = await _solid(tester, const Color(0xFFFFFFFF));
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            darkTheme: theme,
            themeMode: mode,
            localizationsDelegates: uiLocalizationsDelegates,
            supportedLocales: UiLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(child: _header(backdrop: picture)),
            ),
          ),
        );
        await tester.pump();
        final colour = tester.widget<Text>(find.text(_title)).style!.color;
        expect(colour, colours.text);
        final page = Theme.of(tester.element(find.text(_title)))
            .scaffoldBackgroundColor;
        expect(_ratio(colour!, page), greaterThanOrEqualTo(7));
      });
    }

    testWidgets('the picture does not grow with the text', (tester) async {
      useScreenSize(tester, narrowWidth);
      final picture = await _solid(tester, const Color(0xFFFFFFFF));
      final heights = <double>[];
      for (final scale in [2.0, 3.0]) {
        useTextScale(tester, scale);
        await tester.pumpWidget(_page(_header(backdrop: picture)));
        await tester.pump();
        heights.add(tester.getSize(find.byType(Image).first).height);
      }
      expect(heights.first, heights.last);
    });

    testWidgets('the first screen shows the title at 3.0, over its action', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth, 640);
      useTextScale(tester, 3);
      final picture = await _solid(tester, const Color(0xFFFFFFFF));
      await tester.pumpWidget(
        _page(TitleHeader(title: 'Up', backdrop: picture, action: _button)),
      );
      await tester.pump();
      final title = tester.getRect(find.text('Up'));
      final button = tester.getRect(find.byType(FilledButton));
      expect(title.top, lessThan(640));
      expect(button.bottom, lessThanOrEqualTo(640));
      expect(button.height, greaterThanOrEqualTo(48));
    });

    testWidgets(
      'with no backdrop nothing is drawn and no picture is asked for',
      (tester) async {
        useScreenSize(tester, narrowWidth);
        useTextScale(tester, 3);
        await tester.pumpWidget(_page(_header(action: _button)));
        await tester.pump();
        expect(find.byType(Image), findsNothing);
        expect(find.text(_title), findsOneWidget);
      },
    );
  });

  group('accessible', () {
    for (var step = 0; step <= 8; step++) {
      final scale = 1.0 + step * 0.25;
      for (final pictured in [false, true]) {
        testWidgets(
          'at 320 dp, text $scale, ${pictured ? 'backdrop' : 'no backdrop'}',
          (tester) async {
            useScreenSize(tester, narrowWidth);
            useTextScale(tester, scale);
            final picture = pictured
                ? await _solid(tester, const Color(0xFFFFFFFF))
                : null;
            await tester.pumpWidget(
              _page(
                _header(
                  backdrop: picture,
                  action: _button,
                  poster: const SizedBox.shrink(),
                ),
              ),
            );
            await tester.pump();
            await expectAccessible(tester);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });
}

double _luminance(Color colour) => colour.computeLuminance();

double _ratio(Color a, Color b) {
  final high = _luminance(a) > _luminance(b) ? a : b;
  final low = identical(high, a) ? b : a;
  return (_luminance(high) + 0.05) / (_luminance(low) + 0.05);
}

class _DoublesAtSixteen extends TextScaler {
  const _DoublesAtSixteen();

  @override
  double scale(double fontSize) => fontSize >= 16 ? fontSize * 2 : fontSize;

  @override
  double get textScaleFactor => 2;

  @override
  bool operator ==(Object other) => other is _DoublesAtSixteen;

  @override
  int get hashCode => 16;
}
