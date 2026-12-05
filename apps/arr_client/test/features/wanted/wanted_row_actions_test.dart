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
  wanted.server('Shows').cutoff = [
    [wanted.episode('Shows', 3, title: 'Three')],
  ];
  await wanted.pump(tester);
  return wanted;
}

Finder get _first => find.text('S01E01 · One');

SemanticsFinder get _firstNode => find.semantics.byPredicate(
  (node) =>
      node.label.contains('S01E01') &&
      (node.getSemanticsData().customSemanticsActionIds?.isNotEmpty ?? false),
);

Future<void> _perform(WidgetTester tester, String label) async {
  tester.semantics.performAction(
    _firstNode,
    SemanticsAction.customAction,
    args: CustomSemanticsAction.getIdentifier(
      CustomSemanticsAction(label: label),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a horizontal drag on a row writes nothing', (tester) async {
    final wanted = await _start(tester);
    final server = wanted.server('Shows');

    await tester.drag(_first, const Offset(300, 0));
    await tester.pumpAndSettle();
    await tester.drag(_first, const Offset(-300, 0));
    await tester.pumpAndSettle();

    expect(server.searches, isEmpty);
    expect(server.monitoring, isEmpty);
    expect(find.textContaining('episode?'), findsNothing);
    await wanted.stop(tester);
  });

  testWidgets('swiping a row to the left changes the tab, as elsewhere', (
    tester,
  ) async {
    final wanted = await _start(tester);
    final server = wanted.server('Shows');

    await tester.drag(_first, const Offset(-300, 0));
    await tester.pumpAndSettle();

    expect(find.text('S01E03 · Three'), findsOneWidget);
    expect(_first, findsNothing);
    await tester.drag(find.text('S01E03 · Three'), const Offset(300, 0));
    await tester.pumpAndSettle();

    expect(_first, findsOneWidget);
    expect(server.searches, isEmpty);
    expect(server.monitoring, isEmpty);
    await wanted.stop(tester);
  });

  testWidgets('the screen reader offers search and monitoring', (tester) async {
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

    await _perform(tester, 'Search for The Show S01E01');
    expect(wanted.server('Shows').searches, [
      [1],
    ]);
    await wanted.stop(tester);
    semantics.dispose();
  });

  testWidgets('the screen reader action to unmonitor asks first', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final wanted = await _start(tester);
    final server = wanted.server('Shows');

    await _perform(tester, 'Unmonitor The Show S01E01');
    expect(find.text('Unmonitor 1 episode?'), findsOneWidget);
    expect(server.monitoring, isEmpty);

    await tester.tap(find.text('Unmonitor 1 episode'));
    await tester.pumpAndSettle();

    expect(server.monitoring, ['unmonitor 1']);
    await wanted.stop(tester);
    semantics.dispose();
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
