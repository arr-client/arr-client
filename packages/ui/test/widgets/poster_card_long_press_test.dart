import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'app.dart';

Widget _card({VoidCallback? onLongPress, String? label}) => Align(
  alignment: Alignment.topLeft,
  child: PosterCard(
    kind: MediaKind.movie,
    images: const [],
    artwork: null,
    title: 'Heat',
    width: 104,
    onTap: () {},
    onLongPress: onLongPress,
    longPressLabel: label,
  ),
);

List<String> _actions(WidgetTester tester) {
  final data = tester
      .getSemantics(find.bySemanticsLabel('Heat'))
      .getSemanticsData();
  return [
    for (final id in data.customSemanticsActionIds ?? const <int>[])
      CustomSemanticsAction.getAction(id)!.label!,
  ];
}

void main() {
  testWidgets('a long press runs the long press callback', (tester) async {
    var pressed = 0;
    await tester.pumpWidget(
      testApp(_card(onLongPress: () => pressed++, label: 'Request')),
    );

    await tester.longPress(find.byType(PosterCard));

    expect(pressed, 1);
  });

  testWidgets('the same action is in the screen reader action menu', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var pressed = 0;
    await tester.pumpWidget(
      testApp(_card(onLongPress: () => pressed++, label: 'Request')),
    );

    expect(_actions(tester), ['Request']);
    final node = tester.getSemantics(find.bySemanticsLabel('Heat'));
    expect(node.getSemanticsData().hasAction(SemanticsAction.longPress), true);
    tester.semantics.performAction(
      find.semantics.byPredicate(
        (node) =>
            node.label.contains('Heat') &&
            (node.getSemanticsData().customSemanticsActionIds?.isNotEmpty ??
                false),
      ),
      SemanticsAction.customAction,
      args: CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Request'),
      ),
    );

    expect(pressed, 1);
    handle.dispose();
  });

  testWidgets('a card with no long press offers no action and no long press', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(testApp(_card(label: 'Request')));

    expect(_actions(tester), isEmpty);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Heat'))
          .getSemanticsData()
          .hasAction(SemanticsAction.longPress),
      false,
    );
    handle.dispose();
  });

  testWidgets('a tap still opens, and a long press does not tap', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      testApp(
        Align(
          alignment: Alignment.topLeft,
          child: PosterCard(
            kind: MediaKind.movie,
            images: const [],
            artwork: null,
            title: 'Heat',
            width: 104,
            onTap: () => taps++,
            onLongPress: () {},
            longPressLabel: 'Request',
          ),
        ),
      ),
    );

    await tester.tap(find.byType(PosterCard));
    expect(taps, 1);
    await tester.longPress(find.byType(PosterCard));
    expect(taps, 1);
  });
}
