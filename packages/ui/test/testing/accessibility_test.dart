// The accessibility checks catch what they are for.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../widgets/app.dart';

void main() {
  testWidgets('a labelled control of 48 dp with a word passes', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      testApp(
        Column(
          children: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: () {},
              icon: const Icon(Icons.refresh),
            ),
            const Row(
              children: [
                Icon(Icons.error_outline, color: Colors.red),
                Text('Missing'),
              ],
            ),
          ],
        ),
      ),
    );

    await expectAccessible(tester);
    semantics.dispose();
  });

  testWidgets('an icon coloured to mean something, alone, fails', (
    tester,
  ) async {
    await tester.pumpWidget(
      testApp(
        const Center(child: Icon(Icons.error_outline, color: Colors.red)),
      ),
    );

    expect(() => expectColourNotAlone(tester), throwsA(isA<TestFailure>()));
  });

  testWidgets('a small control without a label fails', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      testApp(
        Align(
          alignment: Alignment.topLeft,
          child: GestureDetector(
            onTap: () {},
            child: const SizedBox(width: 20, height: 20),
          ),
        ),
      ),
    );

    await expectLater(expectAccessible(tester), throwsA(isA<TestFailure>()));
    semantics.dispose();
  });

  testWidgets('scrollThrough reaches the end and tolerates no scrolling', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    await tester.pumpWidget(testApp(const Text('fixed')));
    await scrollThrough(tester);

    await tester.pumpWidget(
      testApp(
        ListView(children: [for (var i = 0; i < 50; i++) Text('Row $i')]),
      ),
    );
    await scrollThrough(tester);

    expect(find.text('Row 49'), findsOneWidget);
  });
}
