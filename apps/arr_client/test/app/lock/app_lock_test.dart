/// App lock in the running app (spec story 13, scenario 3;
/// contracts/navigation.md, External entry points).
library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/app/background/notification_target.dart';
import 'package:arr_client/app/lock/device_lock.dart';
import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/features/settings/profiles/profiles_screen.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../background/support.dart';
import '../fake_library.dart';
import '../navigation_test.dart' show open, usePhone;
import '../support.dart';

const _locked = 'arr-client is locked';

/// What the app lock setting is when the app of a test starts.
const _on = AppLock(enabled: true);

/// An app that has been started before with [setting] saved, and one service.
Future<TestApp> _restarted(
  WidgetTester tester,
  AppLock setting, {
  FakeDeviceLock? device,
  FakeNotifications? notifications,
  String Function(String id)? launchedBy,
}) async {
  usePhone(tester);
  final directory = Directory('build/test-lock')..createSync(recursive: true);
  final file = File('${directory.path}/${identityHashCode(tester)}.sqlite');
  if (file.existsSync()) file.deleteSync();
  addTearDown(() {
    if (file.existsSync()) file.deleteSync();
  });
  final module = FakeModule(
    'reporting',
    offers: {CapabilityKind.library},
    library: (context) => FakeLibrary()
      ..route = (ref) => ModuleRoute(
        instanceId: ref.instanceId,
        path: 'reporting/items/${ref.remoteId}',
        query: const {'from': 'tap'},
      ),
  );
  final before = await TestApp.start(
    tester,
    modules: [module],
    database: NativeDatabase(file),
  );
  final id = await before.add(module, 'Films');
  await before.services.preferences.setAppLock(setting);
  await before.stop(tester);

  notifications?.launchedBy = launchedBy?.call(id);
  final app = await TestApp.start(
    tester,
    modules: [module],
    database: NativeDatabase(file),
    deviceLock: device,
    notifications: notifications ?? FakeNotifications(),
  );
  instanceId = id;
  return app;
}

/// The service of [_restarted].
late String instanceId;

Future<void> _lifecycle(
  WidgetTester tester,
  List<AppLifecycleState> states,
) async {
  for (final state in states) {
    tester.binding.handleAppLifecycleStateChanged(state);
    await tester.pump();
  }
}

Future<void> _leave(WidgetTester tester) => _lifecycle(tester, [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
]);

Future<void> _comeBack(WidgetTester tester) async {
  await _lifecycle(tester, [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]);
  await tester.pumpAndSettle();
}

/// Starts the app unlocked, with app lock on.
Future<TestApp> _unlocked(
  WidgetTester tester, {
  AppLock setting = _on,
  FakeNotifications? notifications,
}) async {
  final device = FakeDeviceLock()..next = LockAnswer.passed;
  final app = await _restarted(
    tester,
    setting,
    device: device,
    notifications: notifications,
  );
  await app.pump(tester);
  expect(find.byType(NavigationBar), findsOneWidget);
  device.next = null;
  return app;
}

/// Nothing of the app is there to see: not even built, or if kept, offstage.
void _expectHidden() {
  expect(find.byType(NavigationBar), findsNothing);
  expect(find.textContaining('Films'), findsNothing);
  expect(find.byType(Scaffold), findsNothing);
  expect(find.byType(AlertDialog), findsNothing);
}

void main() {
  testWidgets('a cold start shows nothing before authentication', (
    tester,
  ) async {
    final device = FakeDeviceLock();
    final app = await _restarted(tester, _on, device: device);

    await tester.pumpWidget(app.widget);
    // Every frame from the first, while the services come up.
    for (var frame = 0; frame < 20; frame++) {
      expect(find.byType(Navigator, skipOffstage: false), findsNothing);
      expect(find.byType(Scaffold, skipOffstage: false), findsNothing);
      await settle(tester, until: () => false);
    }

    expect(find.text(_locked), findsOneWidget);
    expect(device.protected, isTrue);
    // Asked once, without being told to.
    expect(device.asked, hasLength(1));
    expect(device.asked.single.title, 'Unlock arr-client');

    device.answer(LockAnswer.passed);
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text(_locked), findsNothing);
    await app.stop(tester);
  });

  testWidgets('a dismissed authentication leaves it locked until asked', (
    tester,
  ) async {
    final device = FakeDeviceLock()..next = LockAnswer.cancelled;
    final app = await _restarted(tester, _on, device: device);
    await app.pump(tester);

    // As the system's dialog closing: not a reason to ask again.
    await _lifecycle(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    await tester.pumpAndSettle();
    expect(device.asked, hasLength(1));
    _expectHidden();

    device.next = LockAnswer.noScreenLock;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.textContaining('has no screen lock'), findsOneWidget);
    _expectHidden();

    device.next = LockAnswer.tooManyAttempts;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Too many attempts'), findsOneWidget);

    device.next = LockAnswer.failed;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.textContaining('could not check'), findsOneWidget);
    _expectHidden();

    device.next = LockAnswer.passed;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('leaving during the system screen does not ask again', (
    tester,
  ) async {
    final device = FakeDeviceLock();
    final app = await _restarted(tester, _on, device: device);
    await app.pump(tester);
    expect(device.asked, hasLength(1));

    // As the PIN screen of older Android: the app stops, then it is dismissed.
    await _leave(tester);
    device.answer(LockAnswer.cancelled);
    await _comeBack(tester);

    expect(device.asked, hasLength(1));
    expect(find.text(_locked), findsOneWidget);

    // Left and opened again: asked again.
    await _leave(tester);
    await _comeBack(tester);
    expect(device.asked, hasLength(2));
    device.answer(LockAnswer.passed);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('locks again only after the chosen delay away', (tester) async {
    final app = await _unlocked(
      tester,
      setting: const AppLock(enabled: true, delaySeconds: 60),
    );
    final device = app.deviceLock;
    final asked = device.asked.length;

    await _leave(tester);
    // From leaving on, before it is decided, nothing is drawn or reachable.
    _expectHidden();
    device.away = const Duration(seconds: 59);
    await _comeBack(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(device.asked, hasLength(asked));

    await _leave(tester);
    device.away = const Duration(seconds: 60);
    final uncovered = device.uncovered;
    await _comeBack(tester);
    _expectHidden();
    expect(find.text(_locked), findsOneWidget);
    expect(device.asked, hasLength(asked + 1));
    expect(device.uncovered, greaterThan(uncovered));

    device.answer(LockAnswer.passed);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);

    // A time away that is not known counts as long.
    await _leave(tester);
    device.away = null;
    await _comeBack(tester);
    expect(find.text(_locked), findsOneWidget);
    device.answer(LockAnswer.passed);
    await tester.pumpAndSettle();
    await app.stop(tester);
  });

  testWidgets('losing the focus alone does not lock', (tester) async {
    final app = await _unlocked(tester);
    final asked = app.deviceLock.asked.length;

    await _lifecycle(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(app.deviceLock.asked, hasLength(asked));
    await app.stop(tester);
  });

  testWidgets('a dialog is covered with the rest, and kept', (tester) async {
    final semantics = tester.ensureSemantics();
    final app = await _unlocked(tester);
    var pressed = 0;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    unawaited(
      showDialog<void>(
        context: tester.element(find.byType(NavigationBar)),
        builder: (context) => AlertDialog(
          content: const Text('Delete Films?'),
          actions: [
            TextButton(
              focusNode: focus,
              autofocus: true,
              onPressed: () => pressed++,
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final where = tester.getCenter(find.text('Delete'));
    expect(focus.hasFocus, isTrue);

    await _leave(tester);
    await _comeBack(tester);

    _expectHidden();
    expect(find.semantics.byLabel('Delete Films?'), findsNothing);
    expect(focus.hasFocus, isFalse);
    await tester.tapAt(where);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    // The unlock button may have taken a key and asked.
    expect(pressed, 0);
    expect(focus.hasFocus, isFalse);

    // Back does not reach it either: the app goes to the background.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(app.deviceLock.left, 1);

    if (!app.services.lock.asking) {
      await tester.tap(find.text('Unlock'));
      await tester.pump();
    }
    app.deviceLock.answer(LockAnswer.passed);
    await tester.pumpAndSettle();
    expect(find.text('Delete Films?'), findsOneWidget);
    expect(pressed, 0);
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('a predictive back gesture does not reach a locked app', (
    tester,
  ) async {
    final app = await _unlocked(tester);
    await open(tester, 'More');
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await _leave(tester);
    await _comeBack(tester);

    Future<void> gesture(String method, [Object? arguments]) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.backGesture.name,
          SystemChannels.backGesture.codec.encodeMethodCall(
            MethodCall(method, arguments),
          ),
          (_) {},
        );
    await gesture('startBackGesture', {
      'touchOffset': [5.0, 300.0],
      'progress': 0.0,
      'swipeEdge': 0,
    });
    await gesture('commitBackGesture');
    await tester.pumpAndSettle();
    expect(app.deviceLock.left, 1);

    app.deviceLock.answer(LockAnswer.passed);
    await tester.pumpAndSettle();
    // Still where it was.
    expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);
    await app.stop(tester);
  });

  // Whoever takes the gesture hears of it: a locked app must be among them,
  // and take it before the router does.
  testWidgets('a locked app takes a predictive back gesture itself', (
    tester,
  ) async {
    final app = await _unlocked(tester);

    Future<Object?> start() async {
      ByteData? reply;
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.backGesture.name,
        SystemChannels.backGesture.codec.encodeMethodCall(
          const MethodCall('startBackGesture', {
            'touchOffset': [5.0, 300.0],
            'progress': 0.0,
            'swipeEdge': 0,
          }),
        ),
        (data) => reply = data,
      );
      return SystemChannels.backGesture.codec.decodeEnvelope(reply!);
    }

    // Nothing to go back to: no one takes it.
    expect(await start(), isFalse);

    await _leave(tester);
    await _comeBack(tester);

    expect(await start(), isTrue);
    app.deviceLock.answer(LockAnswer.passed);
    await tester.pumpAndSettle();
    await app.stop(tester);
  });

  testWidgets('a route pushed from outside does not reach a locked app', (
    tester,
  ) async {
    final app = await _unlocked(tester);

    Future<void> push() async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.navigation.name,
        SystemChannels.navigation.codec.encodeMethodCall(
          MethodCall('pushRouteInformation', {
            'location': profilesLocation,
            'state': null,
          }),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    await _leave(tester);
    await _comeBack(tester);
    await push();
    app.deviceLock.answer(LockAnswer.passed);
    await tester.pumpAndSettle();
    expect(find.byType(ProfilesScreen, skipOffstage: false), findsNothing);

    // The same push does arrive while unlocked.
    await push();
    expect(find.byType(ProfilesScreen), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a notification that started the app waits for the unlock', (
    tester,
  ) async {
    final device = FakeDeviceLock();
    final app = await _restarted(
      tester,
      _on,
      device: device,
      notifications: FakeNotifications(),
      launchedBy: (id) => notificationLocation(
        id,
        NotificationPlace.item,
        item: ItemRef(instanceId: id, kind: MediaKind.movie, remoteId: 5),
      ),
    );
    await app.pump(tester);

    expect(find.textContaining('item 5', skipOffstage: false), findsNothing);
    _expectHidden();

    device.answer(LockAnswer.passed);
    await tester.pumpAndSettle();

    expect(find.text('Films item 5 tap'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a notification tapped while locked waits for the unlock', (
    tester,
  ) async {
    final notifications = FakeNotifications();
    final app = await _unlocked(tester, notifications: notifications);

    await _leave(tester);
    // Delivered before the app is resumed.
    notifications.tap(
      notificationLocation(
        instanceId,
        NotificationPlace.item,
        item: ItemRef(
          instanceId: instanceId,
          kind: MediaKind.movie,
          remoteId: 7,
        ),
      ),
    );
    await _comeBack(tester);

    // Not even opened out of sight.
    expect(find.textContaining('item 7', skipOffstage: false), findsNothing);
    _expectHidden();

    app.deviceLock.answer(LockAnswer.passed);
    await tester.pumpAndSettle();

    expect(find.text('Films item 7 tap'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a chosen setup file is imported only once unlocked', (
    tester,
  ) async {
    final app = await _unlocked(tester);
    app.documents.chosen = Uint8List.fromList('not a setup'.codeUnits);
    // The system's picker: the app leaves the screen while it is open.
    final picker = app.documents.opening = Completer();
    await _openBackup(tester);
    await tester.tap(find.text('Import setup'));
    await tester.pump();
    await _leave(tester);

    picker.complete();
    await _comeBack(tester);

    _expectHidden();
    expect(find.text('Import setup', skipOffstage: false), findsOneWidget);

    app.deviceLock.answer(LockAnswer.passed);
    await tester.pumpAndSettle();

    // The import screen, with what it makes of the file.
    expect(find.textContaining('not a setup export'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a prepared export is not offered over the lock', (tester) async {
    final app = await _unlocked(tester);
    await _openBackup(tester);
    await tester.tap(find.text('Export setup'));
    await tester.pumpAndSettle();

    await _leave(tester);
    var saved = false;
    unawaited(
      app.services.documents
          .save('late.json', Uint8List(1))
          .then((_) => saved = true),
    );
    await _comeBack(tester);
    expect(app.documents.saved, isEmpty);
    expect(saved, isFalse);

    app.deviceLock.answer(LockAnswer.passed);
    await tester.pumpAndSettle();
    expect(app.documents.saved, contains('late.json'));
    // Where the user was.
    expect(find.text('Export setup'), findsWidgets);
    await app.stop(tester);
  });

  testWidgets('with app lock off nothing is locked or protected', (
    tester,
  ) async {
    final device = FakeDeviceLock();
    final app = await _restarted(tester, const AppLock(), device: device);
    await app.pump(tester);

    expect(device.protected, isFalse);
    await _leave(tester);
    await _comeBack(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(device.asked, isEmpty);
    await tester.binding.handlePopRoute();
    expect(device.left, 0);
    await app.stop(tester);
  });

  group('the setting', () {
    Future<TestApp> settings(WidgetTester tester) async {
      usePhone(tester);
      final app = await TestApp.start(tester);
      await app.pump(tester);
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
      return app;
    }

    Future<AppLock> saved(TestApp app) async =>
        (await app.services.preferences.read()).appLock;

    Future<void> tap(WidgetTester tester, String text) async {
      await tester.ensureVisible(find.text(text).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }

    testWidgets('is turned on and off only after authentication', (
      tester,
    ) async {
      final app = await settings(tester);
      final device = app.deviceLock;
      expect(device.protected, isFalse);

      device.next = LockAnswer.noScreenLock;
      await tap(tester, 'App lock');
      expect(find.textContaining('has no screen lock'), findsOneWidget);
      expect(await saved(app), const AppLock());
      expect(device.protected, isFalse);

      device.next = LockAnswer.passed;
      await tap(tester, 'App lock');
      expect(await saved(app), const AppLock(enabled: true));
      expect(device.protected, isTrue);
      // Turned on, not locked: the user has just authenticated.
      expect(find.text(_locked), findsNothing);
      expect(find.text('Immediately'), findsOneWidget);

      device.next = LockAnswer.cancelled;
      await tap(tester, 'App lock');
      expect(await saved(app), const AppLock(enabled: true));

      device.next = LockAnswer.passed;
      await tap(tester, 'App lock');
      expect(await saved(app), const AppLock());
      expect(device.protected, isFalse);
      expect(device.asked.last.reason, contains('change app lock'));
      await app.stop(tester);
    });

    testWidgets('has a delay, changed only after authentication', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final app = await settings(tester);
      app.deviceLock.next = LockAnswer.passed;
      await tap(tester, 'App lock');
      // Two controls, neither over the other.
      await tester.ensureVisible(find.text('Lock after leaving'));
      await tester.pumpAndSettle();
      final toggle = tester.getSemantics(find.byType(SwitchListTile).last);
      final delay = tester.getSemantics(
        find.widgetWithText(ListTile, 'Lock after leaving'),
      );
      expect(delay.label, isNot(contains('App lock')));
      expect(
        MatrixUtils.transformRect(
          delay.transform ?? Matrix4.identity(),
          delay.rect,
        ).overlaps(
          MatrixUtils.transformRect(
            toggle.transform ?? Matrix4.identity(),
            toggle.rect,
          ).deflate(1),
        ),
        isFalse,
      );
      semantics.dispose();

      app.deviceLock.next = LockAnswer.cancelled;
      await tap(tester, 'Lock after leaving');
      await tap(tester, '5 minutes');
      expect((await saved(app)).delaySeconds, 0);

      app.deviceLock.next = LockAnswer.passed;
      await tap(tester, 'Lock after leaving');
      await tap(tester, '5 minutes');
      expect(await saved(app), const AppLock(enabled: true, delaySeconds: 300));
      expect(find.text('5 minutes'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('is not locked by the screen that asks to change it', (
      tester,
    ) async {
      final app = await settings(tester);
      final device = app.deviceLock..next = LockAnswer.passed;
      await tap(tester, 'App lock');

      // Passed on a screen of its own, which stops the app.
      device.next = null;
      await tester.tap(find.text('App lock'));
      await tester.pump();
      await _leave(tester);
      device.answer(LockAnswer.passed);
      await _comeBack(tester);
      expect(find.text(_locked), findsNothing);
      expect(await saved(app), const AppLock());
      await app.stop(tester);
    });

    testWidgets('locks if the app was left instead of answering', (
      tester,
    ) async {
      final app = await settings(tester);
      final device = app.deviceLock..next = LockAnswer.passed;
      await tap(tester, 'App lock');

      device.next = null;
      await tester.tap(find.text('App lock'));
      await tester.pump();
      await _leave(tester);
      device.answer(LockAnswer.cancelled);
      await _comeBack(tester);

      expect(find.text(_locked), findsOneWidget);
      expect(await saved(app), const AppLock(enabled: true));
      device.answer(LockAnswer.passed);
      await tester.pumpAndSettle();
      await app.stop(tester);
    });
  });

  // The app was off screen while the system asked, was back before the answer,
  // and nothing has said yet whether that absence locks it.
  group('a change dismissed after coming back', () {
    Future<TestApp> asked(WidgetTester tester, Duration away) async {
      final app = await _unlocked(
        tester,
        setting: const AppLock(enabled: true, delaySeconds: 60),
      );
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
      await tester.tap(find.text('App lock'));
      await tester.pump();
      app.deviceLock.away = away;
      await _leave(tester);
      await _comeBack(tester);
      // Hidden until the answer decides.
      _expectHidden();
      app.deviceLock.answer(LockAnswer.cancelled);
      await tester.pumpAndSettle();
      return app;
    }

    testWidgets('locks after a long absence', (tester) async {
      final app = await asked(tester, const Duration(seconds: 61));

      expect(find.text(_locked), findsOneWidget);
      _expectHidden();
      app.deviceLock.answer(LockAnswer.passed);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('shows the app again after a short one', (tester) async {
      final app = await asked(tester, const Duration(seconds: 59));

      expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);
      expect(find.text(_locked), findsNothing);
      expect((await app.services.preferences.read()).appLock.enabled, isTrue);
      await app.stop(tester);
    });
  });

  group('a question that is never answered', () {
    testWidgets('to unlock offers a restart, and stays locked', (tester) async {
      final device = FakeDeviceLock();
      final app = await _restarted(tester, _on, device: device);
      await app.pump(tester);

      expect(
        find.text('Waiting for the device to confirm it\'s you.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Restart arr-client'));
      await tester.pumpAndSettle();

      expect(device.restarted, 1);
      expect(find.text(_locked), findsOneWidget);
      _expectHidden();
      await app.stop(tester);
    });

    for (final (what, tile) in [
      ('turn app lock off', 'App lock'),
      ('change the delay', 'Lock after leaving'),
    ]) {
      testWidgets('to $what is not a blank screen, nor a way in', (
        tester,
      ) async {
        final app = await _unlocked(tester);
        final device = app.deviceLock;
        await _toSettings(tester);
        await tester.tap(find.text(tile));
        await tester.pumpAndSettle();
        if (tile != 'App lock') {
          await tester.tap(find.text('5 minutes'));
          await tester.pumpAndSettle();
        }
        final uncovered = device.uncovered;

        await _leave(tester);
        await _comeBack(tester);

        // Not locked, as nothing has decided that, and nothing to see.
        expect(app.services.lock.locked, isFalse);
        expect(app.services.lock.obscured, isTrue);
        expect(find.text(_locked), findsOneWidget);
        expect(find.text('Unlock'), findsNothing);
        _expectHidden();
        // The device's cover is not left over the button.
        expect(device.uncovered, greaterThan(uncovered));

        await tester.tap(find.text('Restart arr-client'));
        await tester.pumpAndSettle();
        expect(device.restarted, 1);
        _expectHidden();
        expect((await app.services.preferences.read()).appLock, _on);
        await app.stop(tester);
      });
    }

    testWidgets('to turn app lock on is said, with a restart', (tester) async {
      usePhone(tester);
      final app = await TestApp.start(tester);
      await app.pump(tester);
      await _toSettings(tester);
      await tester.tap(find.text('App lock'));
      await tester.pump();
      await _leave(tester);
      await _comeBack(tester);
      // Nothing is locked: app lock is not on yet.
      expect(find.byType(NavigationBar), findsOneWidget);

      await tester.tap(find.text('App lock'));
      await tester.pumpAndSettle();

      expect(find.textContaining('has not answered'), findsOneWidget);
      await tester.tap(find.text('Restart arr-client'));
      await tester.pumpAndSettle();
      expect(app.deviceLock.restarted, 1);
      expect(app.deviceLock.asked, hasLength(1));
      expect((await app.services.preferences.read()).appLock, const AppLock());
      await app.stop(tester);
    });
  });

  testWidgets('the lock screen is usable with large text', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final device = FakeDeviceLock()..next = LockAnswer.noScreenLock;
    final app = await _restarted(tester, _on, device: device);
    await app.pump(tester);

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    expect(tester.takeException(), isNull);
    semantics.dispose();
    await app.stop(tester);
  });
}

Future<void> _toSettings(WidgetTester tester) async {
  await open(tester, 'More');
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text('Export and import'),
    100,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.ensureVisible(find.text('App lock'));
  await tester.pumpAndSettle();
}

Future<void> _openBackup(WidgetTester tester) async {
  await open(tester, 'More');
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text('Export and import'),
    100,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.ensureVisible(find.text('Export and import'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Export and import'));
  await tester.pumpAndSettle();
}
