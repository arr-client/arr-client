import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import 'app.dart';

Widget _card({
  double? rating,
  String title = 'Heat',
  PosterChip? chip,
  String? reason,
  double width = 104,
}) => Align(
  alignment: Alignment.topLeft,
  child: PosterCard(
    kind: MediaKind.movie,
    images: const [],
    artwork: null,
    title: title,
    rating: rating,
    chip: chip,
    reason: reason,
    width: width,
  ),
);

void main() {
  testWidgets('a rating shows a star and the number to one decimal', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(_card(rating: 7.237)));
    expect(find.text('7.2'), findsOneWidget);
    expect(find.byIcon(Icons.star), findsOneWidget);
  });

  testWidgets('a card with no rating shows no star and says nothing', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(testApp(_card()));
    expect(find.byIcon(Icons.star), findsNothing);
    expect(find.textContaining(RegExp(r'\d\.\d')), findsNothing);
    expect(find.bySemanticsLabel('Heat'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Rated')), findsNothing);
    handle.dispose();
  });

  testWidgets('the rating is spoken in words, after the state', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      testApp(
        _card(
          rating: 8,
          reason: 'Movie · 1995',
          chip: const PosterChip(icon: Icons.check_circle, label: 'Available'),
        ),
      ),
    );
    expect(
      find.bySemanticsLabel(
        'Heat, Available, Movie · 1995, Rated 8.0 out of 10',
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('a rating and a state chip sit apart and inside the poster', (
    tester,
  ) async {
    await tester.pumpWidget(
      testApp(
        _card(
          rating: 6.5,
          chip: const PosterChip(icon: Icons.check_circle, label: 'Available'),
        ),
      ),
    );
    final card = tester.getRect(find.byType(PosterCard));
    final star = tester.getRect(find.byIcon(Icons.star));
    final check = tester.getRect(find.byIcon(Icons.check_circle));
    expect(star.overlaps(check), isFalse);
    expect(star.left, greaterThanOrEqualTo(card.left));
    expect(star.right, lessThanOrEqualTo(card.right));
    expect(star.bottom, lessThanOrEqualTo(card.top + 104 * 1.5));
  });

  final themes = {
    'light': ArrTheme.light(),
    'dark': ArrTheme.dark(),
    'true black': ArrTheme.dark(trueBlack: true),
  };
  for (final MapEntry(key: name, value: theme) in themes.entries) {
    for (var scale = 1.0; scale <= 3.0; scale += 0.5) {
      testWidgets('fits at 320 dp, $scale times text, $name', (tester) async {
        useScreenSize(tester, narrowWidth);
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            localizationsDelegates: uiLocalizationsDelegates,
            supportedLocales: UiLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: _card(
                rating: 9.9,
                title: 'A very long title that wraps over many lines',
                reason: 'Movie · 2024',
                chip: const PosterChip(
                  icon: Icons.check_circle,
                  label: 'Partly available',
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final card = tester.getRect(find.byType(PosterCard));
        final star = tester.getRect(find.byIcon(Icons.star));
        expect(star.left, greaterThanOrEqualTo(card.left));
        expect(star.right, lessThanOrEqualTo(card.right));
        expect(find.text('9.9'), findsOneWidget);
      });
    }
  }
}
