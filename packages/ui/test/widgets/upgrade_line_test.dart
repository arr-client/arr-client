import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import 'app.dart';

void main() {
  testWidgets('says the count in words with an icon and a button by name', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var searched = 0;
    await tester.pumpWidget(
      testApp(
        UpgradeLine(
          below: 3,
          total: 12,
          title: 'Artist - Album',
          onSearch: () => searched++,
        ),
      ),
    );

    expect(find.text('3 of 12 files below the quality cutoff'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_circle_up), findsOneWidget);
    expect(
      find.bySemanticsLabel('3 of 12 files below the quality cutoff'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Search for upgrades, Artist - Album'),
      findsOneWidget,
    );
    await tester.tap(find.text('Search for upgrades'));
    expect(searched, 1);
    semantics.dispose();
  });

  testWidgets('says a count alone, singular and plural', (tester) async {
    await tester.pumpWidget(
      testApp(
        const Column(
          children: [
            UpgradeLine(below: 1, title: 'A', onSearch: null),
            UpgradeLine(below: 2, title: 'B', onSearch: null),
          ],
        ),
      ),
    );

    expect(find.text('1 file below the quality cutoff'), findsOneWidget);
    expect(find.text('2 files below the quality cutoff'), findsOneWidget);
  });

  testWidgets('shows nothing when no file is below', (tester) async {
    await tester.pumpWidget(
      testApp(const UpgradeLine(below: 0, title: 'A', onSearch: null)),
    );

    expect(find.byType(Text), findsNothing);
    expect(find.byIcon(Icons.arrow_circle_up), findsNothing);
  });

  testWidgets('the button is off without an action', (tester) async {
    await tester.pumpWidget(
      testApp(const UpgradeLine(below: 1, title: 'A', onSearch: null)),
    );

    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Search for upgrades'),
          )
          .onPressed,
      isNull,
    );
  });

  for (var step = 0; step <= 8; step++) {
    final scale = 1 + step * 0.25;
    testWidgets('is accessible and fits 320 dp at ${scale}x text', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      useScreenSize(tester, narrowWidth);
      useTextScale(tester, scale);
      await tester.pumpWidget(
        testApp(
          Padding(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              child: UpgradeLine(
                below: 3,
                total: 12,
                title: 'A Rather Long Artist Name - A Rather Long Album Title',
                onSearch: () {},
              ),
            ),
          ),
          textScale: null,
        ),
      );

      expect(tester.takeException(), isNull);
      await expectAccessible(tester);
      expectColourNotAlone(tester);
      semantics.dispose();
    });
  }
}
