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
  testWidgets('Settings content is capped and centred at 1280 by 800', (
    tester,
  ) async {
    await _settings(tester, const Size(1280, 800), NavigationRail);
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

  testWidgets('Settings keeps its margin on a phone', (tester) async {
    await _settings(tester, const Size(400, 800), NavigationBar);
    final page = _page(tester);
    final leading = tester.getRect(find.byIcon(Icons.notifications_outlined));
    expect(leading.left - page.left, 16);
  });

  testWidgets('Settings keeps its margin at 700 dp', (tester) async {
    await _settings(tester, const Size(700, 800), NavigationRail);
    final page = _page(tester);
    final leading = tester.getRect(find.byIcon(Icons.notifications_outlined));
    expect(leading.left - page.left, 24);
  });
}
