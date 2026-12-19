import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

double contrast(Color a, Color b) {
  final first = a.computeLuminance() + 0.05;
  final second = b.computeLuminance() + 0.05;
  return first > second ? first / second : second / first;
}

void main() {
  final sets = {
    'light': CinemaColors.light,
    'dark': CinemaColors.dark,
    'true black': CinemaColors.trueBlack,
  };

  for (final MapEntry(key: name, value: cinema) in sets.entries) {
    group(name, () {
      final surfaces = {
        'canvas': cinema.canvas,
        'raised': cinema.raised,
        'raisedHigh': cinema.raisedHigh,
      };
      for (final MapEntry(key: surface, value: ground) in surfaces.entries) {
        test('text is readable on $surface', () {
          expect(contrast(cinema.text, ground), greaterThanOrEqualTo(7));
          expect(contrast(cinema.textMuted, ground), greaterThanOrEqualTo(4.5));
          expect(contrast(cinema.textDim, ground), greaterThanOrEqualTo(4.5));
          expect(contrast(cinema.accent, ground), greaterThanOrEqualTo(4.5));
        });
      }

      test('surfaces step up from the canvas', () {
        expect(cinema.raised, isNot(cinema.canvas));
        expect(cinema.raisedHigh, isNot(cinema.raised));
      });
    });
  }

  test('the dark values are the ones of the design', () {
    expect(CinemaColors.dark.canvas, const Color(0xFF0E0E11));
    expect(CinemaColors.dark.accent, const Color(0xFFFFD23F));
    expect(CinemaColors.trueBlack.canvas, const Color(0xFF000000));
    expect(CinemaColors.trueBlack.raised, CinemaColors.dark.canvas);
  });

  test('text over the scrim end is readable over a white picture', () {
    final dark = CinemaColors.dark;
    final over = Color.alphaBlend(dark.scrim, const Color(0xFFFFFFFF));
    expect(contrast(dark.text, over), greaterThanOrEqualTo(7));
    expect(contrast(dark.textMuted, over), greaterThanOrEqualTo(4.5));
  });

  test('the scrim gradient goes from clear to the scrim', () {
    final gradient = CinemaColors.dark.scrimGradient;
    expect(gradient.colors.first.a, 0);
    expect(gradient.colors.last, CinemaColors.dark.scrim);
  });

  test('every theme registers the colours', () {
    expect(ArrTheme.light().extension<CinemaColors>(), CinemaColors.light);
    expect(ArrTheme.dark().extension<CinemaColors>(), CinemaColors.dark);
    expect(
      ArrTheme.dark(trueBlack: true).extension<CinemaColors>(),
      CinemaColors.trueBlack,
    );
  });

  test('the dark scheme uses the surfaces, dynamic colour keeps its own', () {
    final dark = ArrTheme.dark().colorScheme;
    expect(dark.surface, CinemaColors.dark.canvas);
    expect(dark.surfaceContainerLow, CinemaColors.dark.raised);
    expect(dark.surfaceContainerHigh, CinemaColors.dark.raisedHigh);

    final dynamic = ColorScheme.fromSeed(
      seedColor: const Color(0xFFB3261E),
      brightness: Brightness.dark,
    );
    final themed = ArrTheme.dark(dynamicScheme: dynamic);
    expect(
      themed.colorScheme.surfaceContainerHigh,
      dynamic.surfaceContainerHigh,
    );
    expect(themed.extension<CinemaColors>(), CinemaColors.dark);
  });

  test('the colours lerp and copy', () {
    final middle = CinemaColors.dark.lerp(CinemaColors.light, 0.5);
    expect(
      middle.canvas,
      Color.lerp(CinemaColors.dark.canvas, CinemaColors.light.canvas, 0.5),
    );
    expect(CinemaColors.dark.lerp(null, 0.5), CinemaColors.dark);
    expect(
      CinemaColors.dark.copyWith(accent: const Color(0xFF000001)).accent,
      const Color(0xFF000001),
    );
  });

  for (final scale in [1.0, 1.5, 2.0, 3.0]) {
    for (final MapEntry(key: name, value: theme) in {
      'light': ArrTheme.light(),
      'dark': ArrTheme.dark(),
      'true black': ArrTheme.dark(trueBlack: true),
    }.entries) {
      testWidgets('type roles at 320 dp, text $scale, $name', (tester) async {
        useScreenSize(tester, narrowWidth);
        useTextScale(tester, scale);
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Builder(
                builder: (context) => SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Hero title', style: CinemaText.heroTitle(context)),
                      Text(
                        'Rail heading',
                        style: CinemaText.railHeading(context),
                      ),
                      Text('Card title', style: CinemaText.cardTitle(context)),
                      Text(
                        'New episode tonight',
                        style: CinemaText.reason(context),
                      ),
                      Text('Read at 20:04', style: CinemaText.stamp(context)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final cinema = theme.extension<CinemaColors>()!;
        for (final label in ['Hero title', 'Rail heading', 'Card title']) {
          final style = tester.widget<Text>(find.text(label)).style!;
          expect(style.color, cinema.text);
        }
        expect(
          tester.widget<Text>(find.text('New episode tonight')).style!.color,
          cinema.textMuted,
        );
        expect(
          tester.widget<Text>(find.text('Read at 20:04')).style!.color,
          cinema.textDim,
        );
        final hero = tester.widget<Text>(find.text('Hero title')).style!;
        expect(hero.fontWeight, FontWeight.w700);
        final rail = tester.widget<Text>(find.text('Rail heading')).style!;
        expect(rail.fontWeight, FontWeight.w600);
      });
    }
  }
}
