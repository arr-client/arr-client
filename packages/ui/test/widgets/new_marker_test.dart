import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import 'app.dart';

void main() {
  testWidgets('says new, with the count when there is one, by icon and word', (
    tester,
  ) async {
    await tester.pumpWidget(
      testApp(
        const Column(
          children: [NewMarker(), NewMarker(count: 1), NewMarker(count: 12)],
        ),
      ),
    );

    expect(find.text('New'), findsOneWidget);
    expect(find.text('New 1'), findsOneWidget);
    expect(find.text('New 12'), findsOneWidget);
    expect(find.byIcon(Icons.fiber_new), findsNWidgets(3));
  });

  testWidgets('is read as one sentence by a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      testApp(
        const Column(
          children: [NewMarker(), NewMarker(count: 1), NewMarker(count: 2)],
        ),
      ),
    );

    expect(find.bySemanticsLabel('New episode'), findsOneWidget);
    expect(find.bySemanticsLabel('1 new episode'), findsOneWidget);
    expect(find.bySemanticsLabel('2 new episodes'), findsOneWidget);
    expect(find.bySemanticsLabel('New 2'), findsNothing);
    semantics.dispose();
  });

  testWidgets('says caught up in the place of the state word', (tester) async {
    await tester.pumpWidget(
      testApp(
        const Column(
          children: [
            ItemStateLine(ItemState.downloaded, caughtUp: true),
            ItemStateLine(ItemState.downloaded),
          ],
        ),
      ),
    );

    expect(find.text('Caught up'), findsOneWidget);
    expect(find.text('Downloaded'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsNWidgets(2));
  });

  for (final (mode, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ]) {
    testWidgets('is accessible at 200% text on 320 dp, $mode', (tester) async {
      final semantics = tester.ensureSemantics();
      useScreenSize(tester, narrowWidth);
      useTextScale(tester, largestTextScale);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          localizationsDelegates: uiLocalizationsDelegates,
          supportedLocales: UiLocalizations.supportedLocales,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  ItemStateLine(ItemState.downloaded, caughtUp: true),
                  NewMarker(count: 12),
                  NewMarker(),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('New 12'), findsOneWidget);
      await expectAccessible(tester, bothThemes: false);
      semantics.dispose();
    });
  }
}
