library;

import 'package:arr_client/features/home/services_strip.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

final _noon = DateTime(2026, 11, 26, 12);

TextScaler _scalerOf(WidgetTester tester) =>
    MediaQuery.of(tester.element(find.byType(ServicesStrip).first)).textScaler;

void main() {
  testWidgets('the harness scales text from the platform value', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final home = await HomeHarness.start(
      tester,
      now: _noon,
      size: const Size(400, 1400),
    );
    await home.pump(tester);

    expect(_scalerOf(tester).scale(14), 42);
    await home.stop(tester);
  });

  testWidgets('the harness follows a scale set after it was pumped', (
    tester,
  ) async {
    final home = await HomeHarness.start(
      tester,
      now: _noon,
      size: const Size(400, 1400),
    );
    await home.pump(tester);
    expect(_scalerOf(tester).scale(14), 14);

    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pump();

    expect(_scalerOf(tester).scale(14), 28);
    await home.stop(tester);
  });

  testWidgets('an explicit scale wins over the platform value', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final home = await HomeHarness.start(
      tester,
      now: _noon,
      size: const Size(400, 1400),
    );
    await home.pump(tester, textScale: 2);

    expect(_scalerOf(tester).scale(14), 28);
    await home.stop(tester);
  });

  testWidgets('without a platform value the text is not scaled', (
    tester,
  ) async {
    final home = await HomeHarness.start(
      tester,
      now: _noon,
      size: const Size(400, 1400),
    );
    await home.pump(tester);

    expect(_scalerOf(tester).scale(14), 14);
    await home.stop(tester);
  });
}
