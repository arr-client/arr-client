import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import 'app.dart';

Widget _tile({
  double width = 104,
  double height = 156,
  String title = 'The Bear',
  String? detail = '2022, series',
  bool typographic = true,
}) => Center(
  child: SizedBox(
    width: width,
    height: height,
    child: ArtworkPlaceholder(
      title: title,
      detail: detail,
      typographic: typographic,
    ),
  ),
);

void main() {
  testWidgets('the typographic tile sets the title and the detail', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(_tile()));
    expect(find.text('The Bear'), findsOneWidget);
    expect(find.text('2022, series'), findsOneWidget);
    expect(find.text('TB'), findsNothing);
    final title = tester.widget<Text>(find.text('The Bear'));
    expect(title.style!.fontWeight, FontWeight.w700);
    expect(title.maxLines, 4);
    expect(title.textAlign, TextAlign.start);
  });

  testWidgets('the tile has a 2 dp accent bar at the top', (tester) async {
    await tester.pumpWidget(testApp(_tile()));
    final context = tester.element(find.byType(ArtworkPlaceholder));
    final bars = find.byWidgetPredicate(
      (widget) =>
          widget is ColoredBox &&
          widget.color == CinemaColors.of(context).accent,
    );
    expect(bars, findsOneWidget);
    final size = tester.getSize(bars);
    expect(size.height, 2);
    expect(size.width, 104);
    expect(
      tester.getTopLeft(bars).dy,
      tester.getTopLeft(find.byType(ArtworkPlaceholder)).dy,
    );
  });

  testWidgets('a tile under 64 dp keeps its initials', (tester) async {
    await tester.pumpWidget(testApp(_tile(width: 40, height: 60)));
    expect(find.text('TB'), findsOneWidget);
    expect(find.text('The Bear'), findsNothing);
  });

  testWidgets('without the typographic flag the tile is as before', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(_tile(typographic: false)));
    expect(find.text('TB'), findsOneWidget);
  });

  testWidgets('a very long title is cut, not overflowing', (tester) async {
    await tester.pumpWidget(
      testApp(_tile(title: List.filled(40, 'Wonderful').join(' '))),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the tile is hidden from screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(testApp(_tile()));
    expect(find.bySemanticsLabel('The Bear'), findsNothing);
    handle.dispose();
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    testWidgets('reads well at 320 dp, text $scale', (tester) async {
      useScreenSize(tester, narrowWidth);
      useTextScale(tester, scale);
      await tester.pumpWidget(testApp(_tile(), textScale: null));
      await expectAccessible(tester);
    });
  }
}
