library;

import 'dart:ui' show Tristate;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/navigation_test.dart' show usePhone;
import '../../app/support.dart';

Finder get _control => find.byType(SegmentedButton<HomeView>);

Set<HomeView> _selected(WidgetTester tester) =>
    tester.widget<SegmentedButton<HomeView>>(_control).selected;

Future<void> _recreate(WidgetTester tester, TestApp app) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(app.widget);
}

Future<List<Set<HomeView>>> _framesUntilSettled(
  WidgetTester tester, {
  int frames = 30,
}) async {
  final seen = <Set<HomeView>>[];
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(milliseconds: 10));
    if (_control.evaluate().isNotEmpty) seen.add(_selected(tester));
  }
  return seen;
}

Future<TestApp> _start(WidgetTester tester) async {
  usePhone(tester);
  final app = await TestApp.start(tester);
  await app.add(movies, 'Films');
  return app;
}

void main() {
  testWidgets('opens on the services when nothing was chosen', (tester) async {
    final app = await _start(tester);

    await tester.pumpWidget(app.widget);
    final frames = await _framesUntilSettled(tester);

    expect(frames, isNotEmpty);
    expect(frames, everyElement({HomeView.services}));
    await app.stop(tester);
  });

  testWidgets(
    'keeps the overview after the app is made again, on every frame',
    (tester) async {
      final app = await _start(tester);
      await app.pump(tester);
      await tester.tap(find.text('Overview'));
      await settle(tester);
      expect(_selected(tester), {HomeView.overview});

      await _recreate(tester, app);
      final frames = await _framesUntilSettled(tester);

      expect(frames, isNotEmpty);
      expect(frames, everyElement({HomeView.overview}));
      await app.stop(tester);
    },
  );

  testWidgets('keeps the choice in the stored preferences', (tester) async {
    final app = await _start(tester);
    final profile = await app.activeProfile;
    await app.pump(tester);

    await tester.tap(find.text('Overview'));
    await settle(tester);
    expect(await app.services.preferences.homeView(profile), HomeView.overview);

    await tester.tap(
      find.descendant(of: _control, matching: find.text('Services')),
    );
    await settle(tester);
    expect(await app.services.preferences.homeView(profile), HomeView.services);
    await app.stop(tester);
  });

  testWidgets('gives each profile its own choice', (tester) async {
    final app = await _start(tester);
    final first = await app.activeProfile;
    final away = await app.addProfile('Away');
    await app.add(movies, 'Elsewhere', profileId: away);
    await app.pump(tester);
    await tester.tap(find.text('Overview'));
    await settle(tester);

    await app.services.registry.switchTo(away);
    await settle(tester);
    expect(_selected(tester), {HomeView.services});

    await app.services.registry.switchTo(first);
    await settle(tester);
    expect(_selected(tester), {HomeView.overview});

    await app.services.registry.switchTo(away);
    await settle(tester);
    expect(_selected(tester), {HomeView.services});
    expect(await app.services.preferences.homeView(first), HomeView.overview);
    await app.stop(tester);
  });

  testWidgets('opens on the services when the stored value is corrupt', (
    tester,
  ) async {
    final app = await _start(tester);
    final profile = await app.activeProfile;
    await app.services.preferences.saveHomeView(profile, HomeView.overview);
    await app.services.database.customStatement(
      "UPDATE view_preferences SET sort = 'not json' "
      "WHERE library = 'home-view'",
    );

    await tester.pumpWidget(app.widget);
    final frames = await _framesUntilSettled(tester);

    expect(frames, isNotEmpty);
    expect(frames, everyElement({HomeView.services}));
    expect(tester.takeException(), isNull);
    await app.stop(tester);
  });

  testWidgets('announces the selected view and keeps 48 dp targets', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final app = await _start(tester);
    final profile = await app.activeProfile;
    await app.services.preferences.saveHomeView(profile, HomeView.overview);

    await app.pump(tester);
    await settle(tester);

    final overview = tester.getSemantics(find.text('Overview'));
    final services = tester.getSemantics(
      find.descendant(of: _control, matching: find.text('Services')),
    );
    expect(
      overview.getSemanticsData().flagsCollection.isSelected,
      Tristate.isTrue,
    );
    expect(
      services.getSemanticsData().flagsCollection.isSelected,
      Tristate.isFalse,
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
    await app.stop(tester);
  });

  for (final theme in const [
    (ThemeMode.light, false),
    (ThemeMode.dark, false),
    (ThemeMode.dark, true),
  ]) {
    testWidgets('the saved overview holds at 320 dp, text 1.0 to 3.0, '
        '${theme.$1.name}${theme.$2 ? ' true black' : ''}', (tester) async {
      usePhone(tester, const Size(320, 568));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = await TestApp.start(tester);
      await app.add(movies, 'A film server with a rather long name');
      final profile = await app.activeProfile;
      await app.services.preferences.saveHomeView(profile, HomeView.overview);
      await app.services.preferences.setThemeMode(
        theme.$1 == ThemeMode.dark ? AppThemeMode.dark : AppThemeMode.light,
      );
      await app.services.preferences.setTrueBlack(theme.$2);

      for (final scale in const [1.0, 1.5, 2.0, 2.5, 3.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await _recreate(tester, app);
        await _framesUntilSettled(tester);

        expect(_selected(tester), {HomeView.overview}, reason: '$scale');
        expect(tester.takeException(), isNull, reason: '$scale');
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      }
      await app.stop(tester);
    });
  }
}
