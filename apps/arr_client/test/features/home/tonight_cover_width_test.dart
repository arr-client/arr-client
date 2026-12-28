library;

import 'dart:math';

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
  CapabilityKind.library,
};

Future<HomeHarness> _open(WidgetTester tester, Size size) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: size,
    offers: _offers,
    names: const ['Music'],
    category: ModuleCategory.music,
    itemKind: MediaKind.album,
    extra: const <FakeModule>[],
  );
  home.imported(
    'Music',
    'Daft Punk - Discovery',
    DateTime(2026, 11, 26, 9),
    id: 11,
    images: [
      MediaImage(
        type: MediaImageType.cover,
        remoteUrl: Uri.parse('https://images.invalid/disc-cover.jpg'),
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

({double title, double button, double width}) _lefts(WidgetTester tester) {
  final hero = tester.getRect(find.byType(TonightHero));
  final title = tester.getRect(
    find.descendant(
      of: find.byType(TonightHero),
      matching: find.text('Daft Punk - Discovery'),
    ),
  );
  final button = tester.getRect(
    find.widgetWithText(FilledButton, 'Open album'),
  );
  return (
    title: title.left - hero.left,
    button: button.left - hero.left,
    width: hero.width,
  );
}

void main() {
  testWidgets('the album hero details sit in the 840 dp column', (
    tester,
  ) async {
    final home = await _open(tester, const Size(1280, 2000));
    final seen = _lefts(tester);
    expect(seen.width, greaterThan(840));
    expect(seen.title, moreOrLessEquals((seen.width - 840) / 2, epsilon: 0.01));
    expect(
      seen.button,
      moreOrLessEquals((seen.width - 840) / 2, epsilon: 0.01),
    );
    await _finish(tester, home);
  });

  testWidgets('the album hero keeps 16 dp on a phone', (tester) async {
    final home = await _open(tester, const Size(400, 2000));
    final seen = _lefts(tester);
    expect(seen.title, 16);
    expect(seen.button, 16);
    await _finish(tester, home);
  });

  testWidgets('the album hero column starts exactly past 840 dp plus margins', (
    tester,
  ) async {
    final home = await _open(tester, const Size(1280, 2000));
    final shell = tester.getRect(find.byType(TonightHero)).left;
    for (final wide in [839.0, 840.0, 871.0, 872.0, 873.0, 874.0, 1000.0]) {
      tester.view.physicalSize = Size(shell + wide, 2000);
      await tester.pumpAndSettle();
      final seen = _lefts(tester);
      expect(seen.width, moreOrLessEquals(wide, epsilon: 0.01));
      final margin = max(16.0, (wide - 840) / 2);
      expect(seen.title, moreOrLessEquals(margin, epsilon: 0.01));
      expect(seen.button, moreOrLessEquals(margin, epsilon: 0.01));
    }
    await _finish(tester, home);
  });
}
