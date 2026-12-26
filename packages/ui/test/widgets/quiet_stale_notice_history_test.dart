import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import 'app.dart';

void main() {
  final today = DateTime(2026, 12, 19, 21);
  final readAt = DateTime(2026, 12, 19, 20, 4);

  Widget notice({
    ServiceFailure? failure,
    String? source,
    bool actionsOff = false,
    bool rereadBar = true,
    VoidCallback? onRetry,
  }) => QuietStaleNotice(
    rereadBar: rereadBar,
    staleness: Staleness(fetchedAt: readAt, failure: failure),
    onRetry: onRetry ?? () {},
    source: source,
    actionsOff: actionsOff,
    now: today,
  );

  testWidgets('shows the read-at stamp and the reason, with Retry', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      testApp(notice(failure: const Unreachable(), onRetry: () => retries++)),
    );

    expect(find.text('Read at 8:04 PM'), findsOneWidget);
    expect(find.textContaining('The server did not answer'), findsOneWidget);
    expect(find.textContaining('Saved data'), findsNothing);
    await tester.tap(find.text('Retry'));
    expect(retries, 1);
  });

  testWidgets('the stamp is spoken as last read and is not announced', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(testApp(notice(failure: const Unreachable())));

    expect(find.bySemanticsLabel('Last read at 8:04 PM'), findsOneWidget);
    final node = tester.getSemantics(find.byType(ReadStamp));
    expect(node.flagsCollection.isLiveRegion, isFalse);
    handle.dispose();
  });

  testWidgets('while it reads again the stamp stays with a progress bar', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(notice()));

    expect(find.text('Read at 8:04 PM'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('keeps the stamp and no bar when asked for none', (tester) async {
    await tester.pumpWidget(testApp(notice(rereadBar: false)));

    expect(find.text('Read at 8:04 PM'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('names the part and says why changes wait', (tester) async {
    await tester.pumpWidget(
      testApp(notice(source: 'Series', actionsOff: true)),
    );

    expect(find.text('Series'), findsOneWidget);
    expect(
      find.text('Changes and searches wait until this is read again.'),
      findsOneWidget,
    );
  });

  testWidgets('leaves the reason out unless asked', (tester) async {
    await tester.pumpWidget(testApp(notice()));
    expect(
      find.text('Changes and searches wait until this is read again.'),
      findsNothing,
    );
  });

  testWidgets('uses no alert fill, border or history icon', (tester) async {
    await tester.pumpWidget(testApp(notice(failure: const Unreachable())));

    expect(find.byIcon(Icons.history), findsNothing);
    expect(find.byType(Material), findsWidgets);
    expect(
      find.descendant(
        of: find.byType(QuietStaleNotice),
        matching: find.byType(Card),
      ),
      findsNothing,
    );
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    testWidgets('fits 320 dp at ${(scale * 100).round()}% text', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth);
      await tester.pumpWidget(
        testApp(
          SingleChildScrollView(
            child: notice(
              failure: const Unreachable(),
              source: 'Series',
              actionsOff: true,
            ),
          ),
          textScale: scale,
        ),
      );
      expect(tester.takeException(), isNull);
      await expectAccessible(tester);
    });
  }
}
