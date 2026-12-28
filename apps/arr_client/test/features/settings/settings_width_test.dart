library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/navigation_test.dart' show open, usePhone;
import '../../app/support.dart';

Future<void> _settings(WidgetTester tester, Size size, Type navigation) async {
  usePhone(tester, size);
  final app = await TestApp.start(tester);
  await app.pump(tester);
  await open(tester, 'More', navigation);
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
}

Rect _page(WidgetTester tester) => tester.getRect(
  find.descendant(
    of: find.byType(Scaffold).last,
    matching: find.byType(ListView),
  ),
);

void main() {
  testWidgets('Settings content is capped and centred at 1280 wide', (
    tester,
  ) async {
    await _settings(tester, const Size(1280, 2400), NavigationRail);
    final page = _page(tester);
    final leading = tester.getRect(find.byIcon(Icons.notifications_outlined));
    final margin = leading.left - page.left;
    expect(margin, greaterThan(150));
    expect(page.width - 2 * margin, moreOrLessEquals(840, epsilon: 1));
    final tile = tester.getRect(
      find
          .ancestor(
            of: find.text('Notifications'),
            matching: find.byType(ListTile),
          )
          .first,
    );
    final text = tester.getRect(find.text('Notifications'));
    expect(text.right, lessThanOrEqualTo(tile.right - margin));
  });

  testWidgets('Settings margin follows the 840 dp cap to the half dp', (
    tester,
  ) async {
    await _settings(tester, const Size(1280, 2400), NavigationRail);
    final shell = _page(tester).left;
    for (final wide in [839.0, 840.0, 888.0, 889.0, 890.0, 892.0, 1000.0]) {
      tester.view.physicalSize = Size(shell + wide, 2400);
      await tester.pumpAndSettle();
      final page = _page(tester);
      expect(page.width, moreOrLessEquals(wide, epsilon: 0.01));
      final leading = tester.getRect(find.byIcon(Icons.notifications_outlined));
      final margin = leading.left - page.left;
      expect(
        margin,
        moreOrLessEquals(wide > 888 ? (wide - 840) / 2 : 24, epsilon: 0.01),
      );
    }
  });

  testWidgets('Settings keeps its margin on a phone', (tester) async {
    await _settings(tester, const Size(400, 2400), NavigationBar);
    final page = _page(tester);
    final leading = tester.getRect(find.byIcon(Icons.notifications_outlined));
    expect(leading.left - page.left, 16);
  });

  testWidgets('Settings keeps its margin at 700 dp', (tester) async {
    await _settings(tester, const Size(700, 2400), NavigationRail);
    final page = _page(tester);
    final leading = tester.getRect(find.byIcon(Icons.notifications_outlined));
    expect(leading.left - page.left, 24);
  });
}
