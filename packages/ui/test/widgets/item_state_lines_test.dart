import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import 'app.dart';

void main() {
  testWidgets('says each state, and monitoring, in words', (tester) async {
    await tester.pumpWidget(
      testApp(
        ListView(
          children: [
            for (final state in ItemState.values) ItemStateLine(state),
            const MonitoredLine(monitored: true),
            const MonitoredLine(monitored: false),
          ],
        ),
      ),
    );

    for (final word in [
      'Downloading',
      'Needs attention',
      'Downloaded',
      'Partly downloaded',
      'Unmonitored',
      'Unreleased',
      'Missing',
      'Monitored',
      'Not monitored',
    ]) {
      expect(find.text(word), findsOneWidget, reason: word);
    }
  });

  testWidgets('Needs attention is accessible at 200% text in both themes', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    useScreenSize(tester, narrowWidth);
    useTextScale(tester, largestTextScale);
    await tester.pumpWidget(
      testApp(
        const Padding(
          padding: EdgeInsets.all(16),
          child: ItemStateLine(ItemState.needsAttention),
        ),
        textScale: null,
      ),
    );

    expect(find.text('Needs attention'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber), findsOneWidget);
    await expectAccessible(tester);
    expectColourNotAlone(tester);
    semantics.dispose();
  });

  test('the icon of Needs attention has 3:1 contrast in both themes', () {
    double ratio(Color a, Color b) {
      final hi = a.computeLuminance() > b.computeLuminance() ? a : b;
      final lo = identical(hi, a) ? b : a;
      return (hi.computeLuminance() + 0.05) / (lo.computeLuminance() + 0.05);
    }

    for (final theme in [ArrTheme.light(), ArrTheme.dark()]) {
      final colors = theme.colorScheme;
      expect(
        ratio(ItemState.needsAttention.stateColor(colors), colors.surface),
        greaterThanOrEqualTo(3),
        reason: '${theme.brightness}',
      );
    }
  });

  testWidgets('lists each fact as one thing for a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(testApp(const FactList([('Studio', 'Harbour')])));

    expect(find.bySemanticsLabel('Studio\nHarbour'), findsOneWidget);
    semantics.dispose();
  });
}
