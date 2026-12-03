/// App lock is offered from Android 11 (API 30) only: before, the setting is
/// disabled and the lock can never be active, whatever is saved.
library;

import 'dart:io';

import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../navigation_test.dart' show open, usePhone;
import '../support.dart';

Future<void> _toSettings(WidgetTester tester) async {
  await open(tester, 'More');
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text('App lock'),
    100,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.ensureVisible(find.text('App lock'));
  await tester.pumpAndSettle();
}

File _database(String name) {
  final directory = Directory('build/test-lock')..createSync(recursive: true);
  final file = File('${directory.path}/$name.sqlite');
  if (file.existsSync()) file.deleteSync();
  addTearDown(() {
    if (file.existsSync()) file.deleteSync();
  });
  return file;
}

void main() {
  for (final level in [26, 28, 29]) {
    testWidgets('the setting is disabled on API $level', (tester) async {
      usePhone(tester);
      final device = FakeDeviceLock()..apiLevel = level;
      final app = await TestApp.start(tester, deviceLock: device);
      await app.pump(tester);
      await _toSettings(tester);

      expect(find.text('App lock needs Android 11 or later'), findsOneWidget);
      final tile = tester.widget<SwitchListTile>(
        find.ancestor(
          of: find.text('App lock'),
          matching: find.byType(SwitchListTile),
        ),
      );
      expect(tile.onChanged, isNull);
      expect(tile.value, isFalse);

      await tester.tap(find.text('App lock'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(device.asked, isEmpty);
      expect((await app.services.preferences.read()).appLock, const AppLock());
      expect(find.text('Lock after leaving'), findsNothing);
      await app.stop(tester);
    });
  }

  for (final level in [30, 36]) {
    testWidgets('the setting is offered on API $level', (tester) async {
      usePhone(tester);
      final app = await TestApp.start(
        tester,
        deviceLock: FakeDeviceLock()..apiLevel = level,
      );
      await app.pump(tester);
      await _toSettings(tester);

      expect(find.text('App lock needs Android 11 or later'), findsNothing);
      final tile = tester.widget<SwitchListTile>(
        find.ancestor(
          of: find.text('App lock'),
          matching: find.byType(SwitchListTile),
        ),
      );
      expect(tile.onChanged, isNotNull);
      await app.stop(tester);
    });
  }

  testWidgets('a saved setting that says on is never active before API 30', (
    tester,
  ) async {
    usePhone(tester);
    final file = _database('stale');
    final first = await TestApp.start(
      tester,
      database: NativeDatabase(file),
      deviceLock: FakeDeviceLock(),
    );
    await first.services.preferences.setAppLock(
      const AppLock(enabled: true, delaySeconds: 30),
    );
    await first.stop(tester);

    final device = FakeDeviceLock()..apiLevel = 29;
    final app = await TestApp.start(
      tester,
      database: NativeDatabase(file),
      deviceLock: device,
    );
    await app.pump(tester);

    expect(find.text('arr-client is locked'), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(app.services.lock.obscured, isFalse);
    expect(device.asked, isEmpty);
    // Nor is the window kept secure, and what was saved is cleared.
    expect(device.protected, isFalse);
    expect((await app.services.preferences.read()).appLock, const AppLock());

    // Leaving and coming back never locks it.
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('arr-client is locked'), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a preference that turns it on later is ignored', (tester) async {
    usePhone(tester);
    final device = FakeDeviceLock()..apiLevel = 29;
    final app = await TestApp.start(tester, deviceLock: device);
    await app.pump(tester);

    await app.services.preferences.setAppLock(const AppLock(enabled: true));
    await tester.pumpAndSettle();

    expect(app.services.lock.obscured, isFalse);
    expect(app.services.lock.locked, isFalse);
    expect(device.protected, isFalse);
    expect(find.byType(NavigationBar), findsOneWidget);
    await app.stop(tester);
  });
}
