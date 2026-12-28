library;

import 'package:arr_client/features/home/tonight_pick.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/support.dart' show FakeModule;
import 'services_strip_test.dart' show noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
  CapabilityKind.library,
  CapabilityKind.lookup,
  CapabilityKind.history,
};

Future<HomeHarness> _open(WidgetTester tester, Size size) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: size,
    offers: _offers,
    extra: const <FakeModule>[],
  );
  home.imported(
    'Films',
    'Fresh Film',
    DateTime(2026, 11, 26, 9),
    id: 3,
    images: [
      MediaImage(
        type: MediaImageType.fanart,
        remoteUrl: Uri.parse('https://images.invalid/fresh-fanart.jpg'),
      ),
    ],
  );
  await home.pump(tester);
  await tester.pumpAndSettle();
  return home;
}

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.app.stop(tester);
}

({double left, double right}) _gutters(WidgetTester tester) {
  final hero = tester.getRect(find.byType(TonightHero));
  final button = tester.getRect(
    find.descendant(
      of: find.byType(TonightHero),
      matching: find.widgetWithText(FilledButton, 'Open title'),
    ),
  );
  return (left: button.left - hero.left, right: hero.right - button.right);
}

void main() {
  testWidgets('the hero content is capped at 840 dp on a wide window', (
    tester,
  ) async {
    final home = await _open(tester, const Size(1280, 2000));
    final hero = tester.getRect(find.byType(TonightHero));
    final gutters = _gutters(tester);
    expect(hero.width, greaterThan(840));
    expect(gutters.left, moreOrLessEquals((hero.width - 840) / 2, epsilon: 1));
    final title = tester.getRect(
      find.descendant(
        of: find.byType(TonightHero),
        matching: find.text('Fresh Film'),
      ),
    );
    expect(title.left - hero.left, greaterThanOrEqualTo(gutters.left));
    final more = tester.getRect(find.widgetWithText(TextButton, 'More picks'));
    expect(more.left - hero.left, greaterThan(gutters.left - 16));
    await _finish(tester, home);
  });

  testWidgets('the hero margin follows the 840 dp cap to the half dp', (
    tester,
  ) async {
    final home = await _open(tester, const Size(1280, 2000));
    final shell = tester.getRect(find.byType(TonightHero)).left;
    for (final wide in [839.0, 840.0, 871.0, 872.0, 873.0, 874.0, 1000.0]) {
      tester.view.physicalSize = Size(shell + wide, 2000);
      await tester.pumpAndSettle();
      final hero = tester.getRect(find.byType(TonightHero));
      expect(hero.width, moreOrLessEquals(wide, epsilon: 0.01));
      final margin = wide > 888 ? (wide - 840) / 2 : 24;
      expect(
        _gutters(tester).left,
        moreOrLessEquals(margin.toDouble(), epsilon: 0.01),
      );
      final title = tester.getRect(
        find.descendant(
          of: find.byType(TonightHero),
          matching: find.text('Fresh Film'),
        ),
      );
      expect(
        title.left - hero.left,
        moreOrLessEquals(margin.toDouble(), epsilon: 0.01),
      );
    }
    await _finish(tester, home);
  });

  testWidgets('the hero keeps its 16 dp margin on a phone', (tester) async {
    final home = await _open(tester, const Size(400, 2000));
    final gutters = _gutters(tester);
    expect(gutters.left, 16);
    await _finish(tester, home);
  });

  testWidgets(
    'the hero sits on the 24 dp page edge when the window is 840 dp',
    (tester) async {
      final home = await _open(tester, const Size(840, 2000));
      final hero = tester.getRect(find.byType(TonightHero));
      final gutters = _gutters(tester);
      expect(hero.width, lessThan(840));
      expect(gutters.left, 24);
      await _finish(tester, home);
    },
  );
}
