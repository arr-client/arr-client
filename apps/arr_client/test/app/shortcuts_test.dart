library;

import 'dart:io';

import 'package:arr_client/app/lock/device_lock.dart';
import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/app/platform/launcher_shortcuts.dart';
import 'package:arr_client/app/screens/destination_screens.dart';
import 'package:arr_client/features/calendar/calendar_screen.dart';
import 'package:arr_client/features/search/search_screen.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'navigation_test.dart' show bar, open, usePhone;
import 'support.dart';

final _requests = FakeModule(
  'requests',
  offers: {CapabilityKind.discovery, CapabilityKind.request},
);

final _sonarr = FakeModule(
  'sonarr',
  itemKind: MediaKind.series,
  category: ModuleCategory.series,
  offers: {CapabilityKind.library, CapabilityKind.calendar},
);

final _modules = [movies, series, _requests];

Future<TestApp> _start(
  WidgetTester tester, {
  LauncherShortcuts? shortcuts,
  List<FakeModule>? modules,
}) async {
  usePhone(tester);
  final app = await TestApp.start(
    tester,
    modules: modules ?? _modules,
    shortcuts: shortcuts ?? const NoLauncherShortcuts(),
  );
  for (final module in modules ?? _modules) {
    await app.add(module, module.id);
  }
  return app;
}

Finder get _home => find.byType(HomeScreen);

String _selected(WidgetTester tester) {
  final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
  return (bar.destinations[bar.selectedIndex] as NavigationDestination).label;
}

String? _tonightVisit(WidgetTester tester) =>
    tester.widget<HomeScreen>(_home).tonightVisit;

Future<void> _backToHome(WidgetTester tester) async {
  await tester.pageBack();
  await tester.pumpAndSettle();
  expect(_home, findsOneWidget);
}

void main() {
  group('locations', () {
    test('every shortcut is named once and an unknown name is nothing', () {
      expect(LauncherShortcut.values.map((s) => s.name), [
        'tonight',
        'search',
        'calendar',
        'discover',
        'activity',
      ]);
      expect(shortcutNamed('tonight'), LauncherShortcut.tonight);
      expect(shortcutNamed('activity'), LauncherShortcut.activity);
      expect(shortcutNamed('settings'), isNull);
      expect(shortcutNamed(null), isNull);
      expect(shortcutNamed(5), isNull);
    });

    test('the tonight location is Home with a flag and a fresh visit', () {
      final first = Uri.parse(tonightLocation());
      final second = Uri.parse(tonightLocation());

      expect(first.path, '/');
      expect(first.queryParameters['tonight'], '1');
      expect(first.queryParameters['at'], isNot(second.queryParameters['at']));
    });
  });

  group('cold start', () {
    testWidgets('search opens the search page with Home beneath', (
      tester,
    ) async {
      final app = await _start(
        tester,
        shortcuts: FakeShortcuts(LauncherShortcut.search),
      );

      await app.pump(tester);

      expect(find.byType(SearchScreen), findsOneWidget);
      await _backToHome(tester);
      expect(_tonightVisit(tester), isNull);
      await app.stop(tester);
    });

    testWidgets('calendar opens the calendar with Home beneath', (
      tester,
    ) async {
      final app = await _start(
        tester,
        shortcuts: FakeShortcuts(LauncherShortcut.calendar),
      );

      await app.pump(tester);

      expect(find.byType(CalendarScreen), findsOneWidget);
      await _backToHome(tester);
      await app.stop(tester);
    });

    testWidgets('discover opens the Discover tab', (tester) async {
      final app = await _start(
        tester,
        shortcuts: FakeShortcuts(LauncherShortcut.discover),
      );

      await app.pump(tester);

      expect(find.byType(DiscoverScreen), findsOneWidget);
      expect(_selected(tester), 'Discover');
      await app.stop(tester);
    });

    testWidgets('discover without Seerr opens the tab the library gives', (
      tester,
    ) async {
      final app = await _start(
        tester,
        shortcuts: FakeShortcuts(LauncherShortcut.discover),
        modules: [_sonarr],
      );

      await app.pump(tester);

      expect(bar(tester), contains('Discover'));
      expect(find.byType(DiscoverScreen), findsOneWidget);
      expect(_selected(tester), 'Discover');
      await app.stop(tester);
    });

    testWidgets('activity opens the Activity tab', (tester) async {
      final app = await _start(
        tester,
        shortcuts: FakeShortcuts(LauncherShortcut.activity),
      );

      await app.pump(tester);

      expect(find.byType(ActivityScreen), findsOneWidget);
      expect(_selected(tester), 'Activity');
      await app.stop(tester);
    });

    testWidgets('tonight opens Home with the tonight flag', (tester) async {
      final app = await _start(
        tester,
        shortcuts: FakeShortcuts(LauncherShortcut.tonight),
      );

      await app.pump(tester);

      expect(_home, findsOneWidget);
      expect(_tonightVisit(tester), isNotNull);
      await app.stop(tester);
    });

    testWidgets('only the tonight flag on Home counts as a visit', (
      tester,
    ) async {
      final app = await _start(tester);
      await app.pump(tester);
      final router = app.services.navigator.router!;

      router.go('/?tonight=1');
      await tester.pumpAndSettle();
      expect(_tonightVisit(tester), '0');

      router.go('/?tonight=0&at=4');
      await tester.pumpAndSettle();
      expect(_tonightVisit(tester), isNull);

      router.go('/?at=5');
      await tester.pumpAndSettle();
      expect(_tonightVisit(tester), isNull);

      router.go('/?tonight=1&at=6');
      await tester.pumpAndSettle();
      expect(_tonightVisit(tester), '6');
      await app.stop(tester);
    });

    testWidgets('no shortcut leaves Home as it was', (tester) async {
      final app = await _start(tester);

      await app.pump(tester);

      expect(_home, findsOneWidget);
      expect(_tonightVisit(tester), isNull);
      await app.stop(tester);
    });
  });

  group('while running', () {
    Future<(TestApp, FakeShortcuts)> running(WidgetTester tester) async {
      final shortcuts = FakeShortcuts();
      final app = await _start(tester, shortcuts: shortcuts);
      await app.pump(tester);
      await open(tester, 'Activity');
      return (app, shortcuts);
    }

    testWidgets('search opens over Home, not over the tab it was on', (
      tester,
    ) async {
      final (app, shortcuts) = await running(tester);

      shortcuts.open(LauncherShortcut.search);
      await tester.pumpAndSettle();

      expect(find.byType(SearchScreen), findsOneWidget);
      await _backToHome(tester);
      expect(_selected(tester), 'Home');
      await app.stop(tester);
    });

    testWidgets('calendar opens over Home', (tester) async {
      final (app, shortcuts) = await running(tester);

      shortcuts.open(LauncherShortcut.calendar);
      await tester.pumpAndSettle();

      expect(find.byType(CalendarScreen), findsOneWidget);
      await _backToHome(tester);
      expect(_selected(tester), 'Home');
      await app.stop(tester);
    });

    testWidgets('discover switches to the Discover tab', (tester) async {
      final (app, shortcuts) = await running(tester);

      shortcuts.open(LauncherShortcut.discover);
      await tester.pumpAndSettle();

      expect(find.byType(DiscoverScreen), findsOneWidget);
      expect(_selected(tester), 'Discover');
      await app.stop(tester);
    });

    testWidgets('activity switches to the Activity tab', (tester) async {
      final shortcuts = FakeShortcuts();
      final app = await _start(tester, shortcuts: shortcuts);
      await app.pump(tester);
      expect(_selected(tester), 'Home');

      shortcuts.open(LauncherShortcut.activity);
      await tester.pumpAndSettle();

      expect(find.byType(ActivityScreen), findsOneWidget);
      expect(_selected(tester), 'Activity');
      await app.stop(tester);
    });

    testWidgets('tonight returns to Home with a visit each time', (
      tester,
    ) async {
      final (app, shortcuts) = await running(tester);

      shortcuts.open(LauncherShortcut.tonight);
      await tester.pumpAndSettle();
      final first = _tonightVisit(tester);

      expect(_selected(tester), 'Home');
      expect(first, isNotNull);

      await open(tester, 'Activity');
      shortcuts.open(LauncherShortcut.tonight);
      await tester.pumpAndSettle();

      expect(_tonightVisit(tester), isNotNull);
      expect(_tonightVisit(tester), isNot(first));
      await app.stop(tester);
    });

    testWidgets('the app stops listening when it goes', (tester) async {
      final shortcuts = FakeShortcuts();
      final app = await _start(tester, shortcuts: shortcuts);
      await app.pump(tester);

      await app.stop(tester);

      expect(shortcuts.closed, isTrue);
      expect(shortcuts.hasListener, isFalse);
    });
  });

  group('locked', () {
    Future<TestApp> locked(
      WidgetTester tester, {
      required FakeDeviceLock device,
      required LauncherShortcuts shortcuts,
    }) async {
      usePhone(tester);
      final directory = Directory('build/test-shortcuts')
        ..createSync(recursive: true);
      final file = File('${directory.path}/${identityHashCode(tester)}.sqlite');
      if (file.existsSync()) file.deleteSync();
      addTearDown(() {
        if (file.existsSync()) file.deleteSync();
      });
      final before = await TestApp.start(
        tester,
        modules: [movies],
        database: NativeDatabase(file),
      );
      await before.add(movies, 'Films');
      await before.services.preferences.setAppLock(
        const AppLock(enabled: true),
      );
      await before.stop(tester);
      return TestApp.start(
        tester,
        modules: [movies],
        database: NativeDatabase(file),
        deviceLock: device,
        shortcuts: shortcuts,
      );
    }

    Future<void> lifecycle(
      WidgetTester tester,
      List<AppLifecycleState> states,
    ) async {
      for (final state in states) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pump();
      }
    }

    testWidgets('a shortcut at a cold start waits for the unlock', (
      tester,
    ) async {
      final device = FakeDeviceLock();
      final app = await locked(
        tester,
        device: device,
        shortcuts: FakeShortcuts(LauncherShortcut.search),
      );
      await app.pump(tester);

      expect(find.byType(SearchScreen, skipOffstage: false), findsNothing);

      device.answer(LockAnswer.passed);
      await tester.pumpAndSettle();

      expect(find.byType(SearchScreen), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('a shortcut while locked waits for the unlock', (tester) async {
      final device = FakeDeviceLock()..next = LockAnswer.passed;
      final shortcuts = FakeShortcuts();
      final app = await locked(tester, device: device, shortcuts: shortcuts);
      await app.pump(tester);
      expect(find.byType(NavigationBar), findsOneWidget);
      device.next = null;

      await lifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]);
      shortcuts.open(LauncherShortcut.search);
      await lifecycle(tester, [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await tester.pumpAndSettle();

      expect(find.byType(SearchScreen, skipOffstage: false), findsNothing);

      device.answer(LockAnswer.passed);
      await tester.pumpAndSettle();

      expect(find.byType(SearchScreen), findsOneWidget);
      await app.stop(tester);
    });
  });

  group('the platform side', () {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() {
      messenger.setMockMethodCallHandler(SystemLauncherShortcuts.channel, null);
    });

    test('the first shortcut is asked for by name', () async {
      messenger.setMockMethodCallHandler(
        SystemLauncherShortcuts.channel,
        (call) async => call.method == 'initial' ? 'calendar' : null,
      );
      final shortcuts = SystemLauncherShortcuts();

      expect(await shortcuts.initial(), LauncherShortcut.calendar);
      shortcuts.close();
    });

    test(
      'an unknown first shortcut and a missing platform are nothing',
      () async {
        messenger.setMockMethodCallHandler(
          SystemLauncherShortcuts.channel,
          (call) async => 'settings',
        );
        final shortcuts = SystemLauncherShortcuts();
        expect(await shortcuts.initial(), isNull);

        messenger.setMockMethodCallHandler(
          SystemLauncherShortcuts.channel,
          (call) async => throw PlatformException(code: 'gone'),
        );
        expect(await shortcuts.initial(), isNull);

        messenger.setMockMethodCallHandler(
          SystemLauncherShortcuts.channel,
          null,
        );
        expect(await shortcuts.initial(), isNull);
        shortcuts.close();
      },
    );

    test(
      'a shortcut sent while running is heard, an unknown one is not',
      () async {
        final shortcuts = SystemLauncherShortcuts();
        final heard = <LauncherShortcut>[];
        final listening = shortcuts.opened.listen(heard.add);

        Future<void> send(String method, Object? argument) async {
          await messenger.handlePlatformMessage(
            SystemLauncherShortcuts.channel.name,
            SystemLauncherShortcuts.channel.codec.encodeMethodCall(
              MethodCall(method, argument),
            ),
            (_) {},
          );
        }

        await send('opened', 'discover');
        await send('opened', 'settings');
        await send('other', 'activity');
        await Future<void>.delayed(Duration.zero);

        expect(heard, [LauncherShortcut.discover]);
        await listening.cancel();
        shortcuts.close();

        Object? reply = 'unanswered';
        await messenger.handlePlatformMessage(
          SystemLauncherShortcuts.channel.name,
          SystemLauncherShortcuts.channel.codec.encodeMethodCall(
            const MethodCall('opened', 'discover'),
          ),
          (data) => reply = data,
        );
        expect(reply, isNull);
      },
    );
  });
}
