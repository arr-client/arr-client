import 'dart:ui';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/testing/accessibility.dart';

import 'support.dart';

Future<WantedHarness> _start(WidgetTester tester) async {
  final wanted = await WantedHarness.start(
    tester,
    names: ['Shows'],
    size: const Size(400, 800),
  );
  wanted.server('Shows').controlled = true;
  wanted.server('Shows').missing = [
    [
      wanted.episode('Shows', 1, title: 'One'),
      wanted.episode('Shows', 2, title: 'Two'),
    ],
  ];
  await wanted.pump(tester);
  return wanted;
}

Finder get _first => find.text('S01E01 · One');

void main() {
  testWidgets('swiping a row to the right searches for it, as its button', (
    tester,
  ) async {
    final wanted = await _start(tester);
    final server = wanted.server('Shows');

    await tester.drag(_first, const Offset(300, 0));
    await tester.pumpAndSettle();

    expect(server.searches, [
      [1],
    ]);
    expect(_first, findsOneWidget);
    await wanted.stop(tester);
  });

  testWidgets('swiping a row to the left asks before it unmonitors', (
    tester,
  ) async {
    final wanted = await _start(tester);
    final server = wanted.server('Shows');

    await tester.drag(_first, const Offset(-300, 0));
    await tester.pumpAndSettle();

    expect(find.text('Unmonitor 1 episode?'), findsOneWidget);
    expect(server.monitoring, isEmpty);
    await tester.tap(find.text('Unmonitor 1 episode'));
    await tester.pumpAndSettle();

    expect(server.monitoring, ['unmonitor 1']);
    expect(_first, findsOneWidget);
    await wanted.stop(tester);
  });

  testWidgets('a cancelled monitoring writes nothing', (tester) async {
    final wanted = await _start(tester);

    await tester.drag(_first, const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(wanted.server('Shows').monitoring, isEmpty);
    await wanted.stop(tester);
  });

  testWidgets('says the action behind the row with its icon and its word', (
    tester,
  ) async {
    final wanted = await _start(tester);

    final gesture = await tester.startGesture(tester.getCenter(_first));
    await gesture.moveBy(const Offset(40, 0));
    await gesture.moveBy(const Offset(80, 0));
    await tester.pump();
    expect(find.text('Search'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();

    final back = await tester.startGesture(tester.getCenter(_first));
    await back.moveBy(const Offset(-40, 0));
    await back.moveBy(const Offset(-80, 0));
    await tester.pump();
    expect(find.text('Unmonitor'), findsOneWidget);
    await back.up();
    await tester.pumpAndSettle();
    await wanted.stop(tester);
  });

  testWidgets('a short swipe does nothing and the button stays', (
    tester,
  ) async {
    final wanted = await _start(tester);

    await tester.drag(_first, const Offset(40, 0));
    await tester.pumpAndSettle();

    expect(wanted.server('Shows').searches, isEmpty);
    expect(find.byTooltip('Search for The Show S01E01'), findsOneWidget);
    await wanted.stop(tester);
  });

  testWidgets('the screen reader offers the same actions', (tester) async {
    final semantics = tester.ensureSemantics();
    final wanted = await _start(tester);

    final actions = tester
        .getSemantics(_first)
        .getSemanticsData()
        .customSemanticsActionIds!
        .map((id) => CustomSemanticsAction.getAction(id)!.label)
        .toList();
    expect(actions, [
      'Search for The Show S01E01',
      'Unmonitor The Show S01E01',
    ]);

    final id = CustomSemanticsAction.getIdentifier(
      const CustomSemanticsAction(label: 'Search for The Show S01E01'),
    );
    tester.semantics.performAction(
      find.semantics.byPredicate(
        (node) =>
            node.label.contains('S01E01') &&
            (node.getSemanticsData().customSemanticsActionIds?.isNotEmpty ??
                false),
      ),
      SemanticsAction.customAction,
      args: id,
    );
    await tester.pumpAndSettle();

    expect(wanted.server('Shows').searches, [
      [1],
    ]);
    await wanted.stop(tester);
    semantics.dispose();
  });

  testWidgets('selecting rows turns the swipe off', (tester) async {
    final wanted = await _start(tester);

    await tester.tap(find.text('Select'));
    await tester.pump();
    await tester.drag(_first, const Offset(300, 0));
    await tester.pumpAndSettle();

    expect(wanted.server('Shows').searches, isEmpty);
    await wanted.stop(tester);
  });

  testWidgets('fits 320 dp at 200% text', (tester) async {
    final semantics = tester.ensureSemantics();
    final wanted = await WantedHarness.start(
      tester,
      names: ['Shows'],
      size: const Size(320, 800),
    );
    wanted.server('Shows').controlled = true;
    wanted.server('Shows').missing = [
      [wanted.episode('Shows', 1, title: 'A long episode title here')],
    ];
    await wanted.pump(tester, textScale: 2);
    expect(tester.takeException(), isNull);
    await expectAccessibleThroughout(tester);
    await wanted.stop(tester);
    semantics.dispose();
  });
}
