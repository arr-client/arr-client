import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import 'app.dart';

void main() {
  final today = DateTime(2026, 12, 19, 21);

  testWidgets('says when the data was read, with a dim dot', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      testApp(ReadStamp(readAt: DateTime(2026, 12, 19, 20, 4), now: today)),
    );
    expect(find.text('Read at 8:04 PM'), findsOneWidget);
    expect(find.bySemanticsLabel('Last read at 8:04 PM'), findsOneWidget);
    expect(find.byType(Icon), findsNothing);
    final dot = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(ReadStamp),
        matching: find.byType(DecoratedBox),
      ),
    );
    final colour = (dot.decoration as BoxDecoration).color;
    final context = tester.element(find.byType(ReadStamp));
    expect(colour, CinemaColors.of(context).textDim);
    expect(tester.getSize(find.byType(SizedBox).first).width, greaterThan(0));
    final size = tester.getSize(
      find.descendant(
        of: find.byType(ReadStamp),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(size, const Size(6, 6));
    handle.dispose();
  });

  testWidgets('is not a live region', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      testApp(ReadStamp(readAt: DateTime(2026, 12, 19, 20, 4), now: today)),
    );
    final node = tester.getSemantics(find.byType(ReadStamp));
    expect(node.flagsCollection.isLiveRegion, isFalse);
    handle.dispose();
  });

  testWidgets('names the day when it was not read today', (tester) async {
    await tester.pumpWidget(
      testApp(ReadStamp(readAt: DateTime(2026, 12, 17, 20, 4), now: today)),
    );
    final text = tester.widget<Text>(find.textContaining('Read at')).data!;
    expect(text, contains('8:04'));
    expect(text, isNot('Read at 8:04 PM'));
  });

  testWidgets('the words use the dim stamp style', (tester) async {
    await tester.pumpWidget(
      testApp(ReadStamp(readAt: DateTime(2026, 12, 19, 20, 4), now: today)),
    );
    final style = tester.widget<Text>(find.textContaining('Read at')).style!;
    final context = tester.element(find.byType(ReadStamp));
    expect(style.color, CinemaColors.of(context).textDim);
  });

  for (var step = 0; step <= 8; step++) {
    final scale = 1.0 + step * 0.25;
    testWidgets('fits and reads well at 320 dp, text $scale', (tester) async {
      useScreenSize(tester, narrowWidth);
      useTextScale(tester, scale);
      await tester.pumpWidget(
        testApp(
          ReadStamp(readAt: DateTime(2026, 12, 17, 20, 4), now: today),
          textScale: null,
        ),
      );
      await expectAccessible(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
