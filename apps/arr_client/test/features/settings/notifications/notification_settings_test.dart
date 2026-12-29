library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../../app/background/support.dart';
import '../../../app/navigation_test.dart' show open, usePhone;
import '../../../app/support.dart';

const _imported = 'Something is ready to watch';
const _problem = 'Download failed or needs attention';
const _health = 'A service reports a problem';
const _pending = 'New request waiting for approval';
const _own = 'My request approved, declined or available';
const _failed = 'Request that could not be sent to Radarr or Sonarr';
const _allowed = 'The app may show notifications';
const _refused = 'Notifications are not allowed';
const _settingsButton = 'Open system settings';
const _allowButton = 'Allow notifications';

final _requests = FakeModule('requests', offers: {CapabilityKind.request});

late TestApp _app;
late FakeNotifications _device;
late FakeCheck _check;
late FakeReports _reports;
late ReportingModule _module;

Future<void> _start(WidgetTester tester) async {
  _device = FakeNotifications();
  _check = FakeCheck();
  _reports = FakeReports();
  _module = ReportingModule(_reports);
  _app = await TestApp.start(
    tester,
    modules: [_module, _requests, downloads],
    notifications: _device,
    periodicCheck: _check,
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
  await settle(tester);
}

Future<void> _show(WidgetTester tester) async {
  await _app.pump(tester);
  await open(tester, 'More');
  await _tap(tester, find.text('Settings'));
  await _tap(tester, find.text('Notifications'));
}

Future<void> _showAll(WidgetTester tester) async {
  usePhone(tester, const Size(400, 2000));
  await _show(tester);
  if (find.text('More choices').evaluate().isNotEmpty) {
    await _tap(tester, find.text('More choices'));
  }
}

Finder _heading(String name) => find.descendant(
  of: find.byKey(const ValueKey('byService')),
  matching: find.text(name),
);

Finder _switch(String title) => find.widgetWithText(SwitchListTile, title);

bool _isOn(WidgetTester tester, String title) =>
    tester.widget<SwitchListTile>(_switch(title)).value;

Future<Set<NotificationEventType>> _subscribed(String id) =>
    _app.services.notifications.engine.subscribed(id);

Future<void> _resume(WidgetTester tester) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpAndSettle();
  await settle(tester);
}

void main() {
  testWidgets('all are off, and opening asks and schedules nothing', (
    tester,
  ) async {
    await _start(tester);
    await _app.add(_module, 'Films');
    _device.isAllowed = false;
    await _showAll(tester);

    for (final title in [_imported, _problem, _health]) {
      expect(_isOn(tester, title), isFalse, reason: title);
    }
    expect(_switch(_pending), findsNothing);
    expect(_switch(_own), findsNothing);
    expect(_switch(_failed), findsNothing);
    expect(_device.requests, 0);
    expect(_check.isScheduled, isFalse);
    await _app.stop(tester);
  });

  testWidgets('trouble kinds sit under a quiet Service health heading, below '
      'the content kinds', (tester) async {
    await _start(tester);
    await _app.add(_module, 'Films');
    _device.isAllowed = true;
    await _showAll(tester);

    final heading = tester.getTopLeft(find.text('Service health')).dy;
    expect(find.text('Quiet: no sound and no pop-up.'), findsOneWidget);
    expect(tester.getTopLeft(_switch(_imported)).dy, lessThan(heading));
    expect(tester.getTopLeft(_switch(_problem)).dy, greaterThan(heading));
    expect(tester.getTopLeft(_switch(_health)).dy, greaterThan(heading));
    await _app.stop(tester);
  });

  testWidgets('delivery is explained as periodic and possibly delayed', (
    tester,
  ) async {
    await _start(tester);
    await _showAll(tester);

    for (final part in [
      'without a push server',
      'at most every 15 minutes',
      'Delivery may be delayed',
      'next successful check',
      'More than 5 events',
      'Only the active profile, Default, is checked',
    ]) {
      expect(find.textContaining(part), findsOneWidget, reason: part);
    }
    await _app.stop(tester);
  });

  testWidgets('turning on subscribes, asks and has checks scheduled', (
    tester,
  ) async {
    await _start(tester);
    final id = await _app.add(_module, 'Films');
    _reports.imported(id, 'Old');
    _device
      ..isAllowed = false
      ..answer = true;
    await _showAll(tester);
    expect(find.text(_refused), findsOneWidget);

    await _tap(tester, _switch(_imported));

    expect(_isOn(tester, _imported), isTrue);
    expect(_isOn(tester, _health), isFalse);
    expect(await _subscribed(id), {NotificationEventType.imported});
    expect(_device.requests, 1);
    expect(find.text(_allowed), findsOneWidget);
    expect(find.text(_refused), findsNothing);
    expect(_check.isScheduled, isTrue);
    expect(_reports.reads, greaterThan(0));
    expect(
      await _app.services.notifications.engine.check(
        _app.services.registry.scope!,
      ),
      isEmpty,
    );

    await _tap(tester, _switch(_imported));

    expect(_isOn(tester, _imported), isFalse);
    expect(await _subscribed(id), isEmpty);
    expect(_device.requests, 1, reason: 'turning off asks nothing');
    expect(_check.isScheduled, isFalse);
    await _app.stop(tester);
  });

  testWidgets('a refusal is said, the choice kept and settings offered', (
    tester,
  ) async {
    await _start(tester);
    final id = await _app.add(_module, 'Films');
    _device
      ..isAllowed = false
      ..answer = false;
    await _showAll(tester);

    await _tap(tester, _switch(_health));

    expect(_device.requests, 1);
    expect(_isOn(tester, _health), isTrue);
    expect(await _subscribed(id), {NotificationEventType.healthIssue});
    expect(find.text(_refused), findsOneWidget);

    await _tap(tester, find.text(_settingsButton));
    expect(_device.settingsOpened, 1);

    _device.isAllowed = true;
    await _resume(tester);
    expect(find.text(_allowed), findsOneWidget);
    expect(find.text(_settingsButton), findsNothing);
    await _app.stop(tester);
  });

  testWidgets('subscriptions not yet allowed can be allowed', (tester) async {
    await _start(tester);
    final id = await _app.add(_module, 'Films');
    await _app.services.notifications.engine.subscribe(
      _app.services.registry.scope!.instance(id)!,
      NotificationEventType.imported,
    );
    _device
      ..isAllowed = false
      ..answer = false;
    await _showAll(tester);

    expect(_isOn(tester, _imported), isTrue);
    expect(find.text(_refused), findsOneWidget);
    expect(find.textContaining('Some are turned on below'), findsOneWidget);
    expect(find.text(_settingsButton), findsOneWidget);
    expect(_check.isScheduled, isTrue);
    expect(_device.requests, 0, reason: 'only the user asks');

    await _tap(tester, find.text(_allowButton));
    expect(_device.requests, 1);
    expect(find.textContaining('still not allowed'), findsOneWidget);
    expect(find.text(_refused), findsOneWidget);

    _device.answer = true;
    await _tap(tester, find.text(_allowButton));
    expect(_device.requests, 2);
    expect(find.text(_allowed), findsOneWidget);
    expect(find.text(_allowButton), findsNothing);
    expect(await _subscribed(id), {NotificationEventType.imported});
    await _app.stop(tester);
  });

  testWidgets('with nothing turned on there is nothing to ask for', (
    tester,
  ) async {
    await _start(tester);
    await _app.add(_module, 'Films');
    _device.isAllowed = false;
    await _showAll(tester);

    expect(find.text(_refused), findsOneWidget);
    expect(find.text(_settingsButton), findsOneWidget);
    expect(find.text(_allowButton), findsNothing);
    await _app.stop(tester);
  });

  testWidgets('a permission revoked meanwhile is said on return', (
    tester,
  ) async {
    await _start(tester);
    await _showAll(tester);
    expect(find.text(_allowed), findsNothing);
    expect(find.text(_refused), findsNothing);

    _device.isAllowed = false;
    await _resume(tester);

    expect(find.text(_refused), findsOneWidget);
    expect(find.text(_settingsButton), findsOneWidget);
    await _app.stop(tester);
  });

  testWidgets('a question that fails keeps the subscription', (tester) async {
    await _start(tester);
    final id = await _app.add(_module, 'Films');
    _device.requestFailure = Exception('in progress');
    await _showAll(tester);

    await _tap(tester, _switch(_imported));

    expect(await _subscribed(id), {NotificationEventType.imported});
    expect(_isOn(tester, _imported), isTrue);
    expect(find.byType(SnackBar), findsNothing);
    await _app.stop(tester);
  });

  testWidgets('lists what each enabled service of the profile offers', (
    tester,
  ) async {
    await _start(tester);
    final films = await _app.add(_module, 'Films');
    await _app.add(_requests, 'Asks');
    await _app.add(downloads, 'Torrents');
    await _app.add(_module, 'Resting', enabled: false);
    final away = await _app.addProfile('Away');
    await _app.add(_module, 'Cabin', profileId: away);
    await _showAll(tester);

    expect(_heading('Films'), findsOneWidget);
    expect(_heading('Asks'), findsOneWidget);
    for (final name in ['Torrents', 'Resting', 'Cabin']) {
      expect(find.text(name), findsNothing, reason: name);
    }
    for (final title in [
      _imported,
      _problem,
      _health,
      _pending,
      _own,
      _failed,
    ]) {
      expect(_switch(title), findsOneWidget, reason: title);
    }
    expect(find.textContaining('turned off are not checked'), findsOneWidget);

    await _app.services.notifications.engine.subscribe(
      _app.services.registry.scope!.instance(films)!,
      NotificationEventType.imported,
    );
    await tester.pumpAndSettle();
    await settle(tester);
    expect(_isOn(tester, _imported), isTrue);

    await _app.services.registry.switchTo(away);
    await tester.pumpAndSettle();
    await settle(tester);
    expect(_heading('Cabin'), findsOneWidget);
    expect(find.text('Films'), findsNothing);
    expect(_isOn(tester, _imported), isFalse);
    expect(find.textContaining('active profile, Away,'), findsOneWidget);
    expect(find.textContaining('turned off are not checked'), findsNothing);
    await _app.stop(tester);
  });

  testWidgets('says so when nothing can be notified about', (tester) async {
    await _start(tester);
    await _app.add(downloads, 'Torrents');
    await _showAll(tester);

    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.textContaining('has anything to notify'), findsOneWidget);
    await _app.stop(tester);
  });

  testWidgets('without switches, none is said to be there to turn on', (
    tester,
  ) async {
    await _start(tester);
    await _app.add(downloads, 'Torrents');
    _device.isAllowed = false;
    await _showAll(tester);

    expect(find.text(_refused), findsOneWidget);
    expect(find.textContaining('has anything to notify'), findsOneWidget);
    expect(find.textContaining('Turning one on'), findsNothing);
    expect(find.textContaining('turned on below'), findsNothing);
    expect(
      find.textContaining('until you allow them in the system settings'),
      findsOneWidget,
    );
    expect(find.text(_settingsButton), findsOneWidget);
    expect(find.text(_allowButton), findsNothing);
    await _app.stop(tester);
  });

  testWidgets('with switches to turn on, it says that this asks', (
    tester,
  ) async {
    await _start(tester);
    await _app.add(_module, 'Films');
    _device.isAllowed = false;
    await _showAll(tester);

    expect(find.textContaining('Turning one on below'), findsOneWidget);
    await _app.stop(tester);
  });

  testWidgets('an event on but no longer offered can be turned off', (
    tester,
  ) async {
    await _start(tester);
    final id = await _app.add(_module, 'Films');
    await _app.services.notifications.engine.subscribe(
      _app.services.registry.scope!.instance(id)!,
      NotificationEventType.pendingRequest,
    );
    await _showAll(tester);

    expect(_isOn(tester, _pending), isTrue);
    expect(_switch(_own), findsNothing);

    await _tap(tester, _switch(_pending));

    expect(await _subscribed(id), isEmpty);
    expect(_switch(_pending), findsNothing);
    await _app.stop(tester);
  });

  testWidgets('a change that cannot be saved is said', (tester) async {
    await _start(tester);
    final id = await _app.add(_module, 'Films');
    await _app.services.database.customStatement(
      'CREATE TRIGGER refuse BEFORE INSERT ON notification_subscriptions '
      "BEGIN SELECT RAISE(ABORT, 'refused'); END",
    );
    await _showAll(tester);

    await _tap(tester, _switch(_imported));

    expect(
      find.text('The change could not be saved. Try again.'),
      findsOneWidget,
    );
    expect(_isOn(tester, _imported), isFalse);
    expect(await _subscribed(id), isEmpty);
    await _app.stop(tester);
  });

  testWidgets('system settings that cannot be opened are said', (tester) async {
    await _start(tester);
    _device
      ..isAllowed = false
      ..settingsFailure = Exception('no such activity');
    await _showAll(tester);

    await _tap(tester, find.text(_settingsButton));

    expect(
      find.text('The system settings could not be opened.'),
      findsOneWidget,
    );
    await _app.stop(tester);
  });

  testWidgets('a permission that cannot be read is said, not guessed', (
    tester,
  ) async {
    const unknown = 'Whether notifications are allowed could not be read';
    await _start(tester);
    _device.allowedFailure = Exception('no answer');
    await _showAll(tester);

    expect(find.text(unknown), findsOneWidget);
    expect(find.text(_allowed), findsNothing);
    expect(find.text(_refused), findsNothing);
    expect(find.text(_settingsButton), findsOneWidget);

    _device.allowedFailure = null;
    await _resume(tester);
    expect(find.text(_allowed), findsNothing);
    expect(find.text(_refused), findsNothing);
    expect(find.text(unknown), findsNothing);

    _device.allowedFailure = Exception('no answer');
    await _resume(tester);
    expect(find.text(unknown), findsOneWidget);
    expect(find.text(_allowed), findsNothing);
    await _app.stop(tester);
  });

  testWidgets('two taps before the switch has moved turn it on once', (
    tester,
  ) async {
    await _start(tester);
    final id = await _app.add(_module, 'Films');
    await _showAll(tester);

    await tester.tap(_switch(_imported));
    await tester.tap(_switch(_imported));
    await tester.pumpAndSettle();
    await settle(tester);

    expect(_isOn(tester, _imported), isTrue);
    expect(await _subscribed(id), {NotificationEventType.imported});
    expect(find.byType(SnackBar), findsNothing);
    expect(_check.isScheduled, isTrue);
    await _app.stop(tester);
  });

  testWidgets('off again while the service is still being asked stays off', (
    tester,
  ) async {
    await _start(tester);
    final id = await _app.add(_module, 'Films');
    _reports.imported(id, 'Old');
    await _showAll(tester);
    final gate = _reports.gate = Completer<void>();
    final before = _reports.reads;

    await _tap(tester, _switch(_imported));
    expect(_reports.reads, before + 1);
    expect(_isOn(tester, _imported), isTrue);
    await _tap(tester, _switch(_imported));
    expect(_isOn(tester, _imported), isFalse);

    gate.complete();
    await tester.pumpAndSettle();
    await settle(tester);

    expect(_isOn(tester, _imported), isFalse);
    expect(await _subscribed(id), isEmpty);
    final database = _app.services.database;
    expect(await database.select(database.eventMarkers).get(), isEmpty);
    expect(find.byType(SnackBar), findsNothing);
    expect(_check.isScheduled, isFalse);
    await _app.stop(tester);
  });

  testWidgets('the failed request switch is off, turns on and off again', (
    tester,
  ) async {
    await _start(tester);
    final id = await _app.add(_requests, 'Asks');
    _device.isAllowed = true;
    await _showAll(tester);

    expect(_isOn(tester, _failed), isFalse);
    expect(await _subscribed(id), isEmpty);

    await _tap(tester, _switch(_failed));

    expect(_isOn(tester, _failed), isTrue);
    expect(await _subscribed(id), {NotificationEventType.failedRequest});
    expect(_check.isScheduled, isTrue);

    await _tap(tester, _switch(_failed));

    expect(_isOn(tester, _failed), isFalse);
    expect(await _subscribed(id), isEmpty);
    await _app.stop(tester);
  });

  testWidgets('the failed request switch is said whole at 320 dp and 300% '
      'text', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _start(tester);
    await _app.add(_requests, 'Asks');
    _device.isAllowed = false;
    usePhone(tester, const Size(320, 640));
    await _app.pump(tester);
    await open(tester, 'More');
    await _tap(tester, find.text('Settings'));
    await tester.scrollUntilVisible(
      find.text('Notifications'),
      200,
      scrollable: find.byType(Scrollable).last,
      maxScrolls: 200,
    );
    await _tap(tester, find.text('Notifications'));
    await tester.scrollUntilVisible(
      find.text('More choices'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await _tap(tester, find.text('More choices'));
    await tester.scrollUntilVisible(
      _switch(_failed),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(_switch(_failed));
    await tester.pumpAndSettle();

    expect(
      tester.getSemantics(_switch(_failed)),
      isSemantics(hasToggledState: true, isToggled: false, hasTapAction: true),
    );
    await expectAccessibleThroughout(tester, pages: 120);
    expect(tester.takeException(), isNull);
    semantics.dispose();
    await _app.stop(tester);
  });

  testWidgets('can be used at 200% text with a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    usePhone(tester);
    await _start(tester);
    final id = await _app.add(_module, 'Films');
    await _app.services.notifications.engine.subscribe(
      _app.services.registry.scope!.instance(id)!,
      NotificationEventType.imported,
    );
    _device.isAllowed = false;
    await _app.pump(tester);
    await open(tester, 'More');
    await _tap(tester, find.text('Settings'));
    await tester.scrollUntilVisible(
      find.text('Notifications'),
      200,
      scrollable: find.byType(Scrollable).last,
      maxScrolls: 200,
    );
    await _tap(tester, find.text('Notifications'));

    await expectAccessibleThroughout(tester);

    await tester.scrollUntilVisible(
      find.text('More choices'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await _tap(tester, find.text('More choices'));
    await tester.scrollUntilVisible(
      _switch(_health),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(_switch(_health));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(_switch(_health)),
      isSemantics(hasToggledState: true, isToggled: false, hasTapAction: true),
    );
    await expectAccessibleThroughout(tester);
    expect(tester.takeException(), isNull);
    semantics.dispose();
    await _app.stop(tester);
  });
}
