library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:arr_client/app/background/background_check.dart';
import 'package:arr_client/app/background/device_notifications.dart';
import 'package:arr_client/app/background/periodic_check.dart';
import 'package:arr_client/app/composition.dart';
import 'package:arr_client/app/platform/local_network.dart';
import 'package:core/core.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/seerr_module.dart';
import 'package:workmanager/workmanager.dart';

import 'support/fake_seerr.dart';
import 'support/fake_server.dart';
import 'support/fake_services.dart';
import 'support/flows.dart';
import 'support/harness.dart';
import 'support/host.dart';

const key = 'zq-key-0123456789';

const checkName = 'notification-check';

const downloadProblem = 'Download needs attention';

typedef Shown = (String, String);

@pragma('vm:entry-point')
void probeBackgroundEngine() {
  Workmanager().executeTask((task, input) async {
    final report = <String, Object?>{'checked': false};
    try {
      final notifications = LocalNotifications();
      await runBackgroundCheck(
        notifications: notifications,
        start: () {
          report['checked'] = true;
          return startOnDevice(inBackground: true);
        },
      );
      report['allowed'] = await notifications.allowed();
      report['localNetwork'] = (await DeviceLocalNetworkPermission().status(
        '192.168.1.1',
      )).name;
    } catch (error) {
      report['error'] = '${error.runtimeType}';
    }
    if (input?['report'] case final String address) {
      final client = HttpClient();
      final request = await client.postUrl(Uri.parse(address));
      request.write(jsonEncode(report));
      await (await request.close()).drain<void>();
      client.close();
    }
    return true;
  });
}

void main() {
  late SeerrLocalizations seerrWords;

  setUpAll(() async {
    seerrWords = await SeerrLocalizations.delegate.load(const Locale('en'));
  });

  notificationTest('is off until turned on for a service and event, says that '
      'delivery is periodic, and while not allowed says so, offers the system '
      'settings and checks nothing', (app) async {
    expect(
      await allowedBySystem(),
      isFalse,
      reason: 'the app must be newly installed',
    );
    final films = Films();
    final attic = Films();
    final seerr = FakeSeerr(apiKey: key, titles: []);
    final filmsServer = await app.serve(films.call);
    final atticServer = await app.serve(attic.call);
    final seerrServer = await app.serve(seerr.call);
    final filmsId = await app.connect(
      'radarr',
      'Films',
      filmsServer,
      apiKey: key,
    );
    final atticId = await app.connect(
      'radarr',
      'Attic',
      atticServer,
      apiKey: key,
    );
    final seerrId = await app.connect(
      'seerr',
      'Seerr',
      seerrServer,
      apiKey: key,
    );

    await app.openNotificationSettings();
    await app.openByService();
    for (final (id, labels) in [
      (
        filmsId,
        [
          strings.notifyImported,
          strings.notifyDownloadProblem,
          strings.notifyHealth,
        ],
      ),
      (
        atticId,
        [
          strings.notifyImported,
          strings.notifyDownloadProblem,
          strings.notifyHealth,
        ],
      ),
      (seerrId, [strings.notifyPendingRequest, strings.notifyOwnRequest]),
    ]) {
      for (final label in labels) {
        await app.reveal(app.toggle(id, label));
        expect(app.isOn(id, label), isFalse, reason: '$id: $label');
      }
    }
    expect(await app.subscriptions(), isEmpty);
    expect(await Workmanager().isScheduledByUniqueName(checkName), isFalse);

    await app.reveal(app.toggle(filmsId, strings.notifyImported));
    await app.answerQuestion(
      HostAction.refusePermission,
      () => app.tap(app.toggle(filmsId, strings.notifyImported)),
    );
    await app.untilBaseline(filmsId, NotificationEventType.imported);
    await app.until(
      () async => Workmanager().isScheduledByUniqueName(checkName),
      'the check to be scheduled',
    );
    expect(await app.subscriptions(), {
      filmsId: {NotificationEventType.imported},
    });
    expect(await app.baselines(), ['$filmsId imported']);
    expect(app.isOn(filmsId, strings.notifyImported), isTrue);
    await app.reveal(app.toggle(atticId, strings.notifyImported));
    expect(app.isOn(atticId, strings.notifyImported), isFalse);

    await app.reveal(find.text(strings.deliveryPeriodic), up: true);
    expect(find.text(strings.deliveryDelayed), findsOneWidget);
    await app.reveal(find.text(strings.notificationsNotAllowed), up: true);
    expect(find.text(strings.notificationsBlockedAbout), findsOneWidget);
    expect(app.button(strings.notificationsOpenSettings), findsOneWidget);
    expect(app.button(strings.notificationsAllow), findsOneWidget);

    films.imported('Amber.Anchor.2001');
    await app.stop();
    final filmsAsked = filmsServer.requests.length;
    final atticAsked = atticServer.requests.length;
    final denied = await app.probeInBackground();
    expect(denied, {
      'checked': false,
      'allowed': false,
      'localNetwork': LocalNetworkPermissionState.notRequired.name,
    });
    expect(filmsServer.requests, hasLength(filmsAsked));
    expect(atticServer.requests, hasLength(atticAsked));
    expect(await shownNotifications(), isEmpty);
    await app.reopen();

    await app.openNotificationSettings();
    await app.leaveApp(
      HostAction.allowInSystemSettings,
      () => app.tap(app.button(strings.notificationsOpenSettings)),
    );
    await app.waitFor(find.text(strings.notificationsAllowed));
    expect(find.text(strings.notificationsNotAllowed), findsNothing);

    await app.stop();
    final atticBefore = atticServer.requests.length;
    final allowed = await app.probeInBackground();
    expect(allowed['allowed'], isTrue);
    expect(allowed['checked'], isTrue);
    expect(allowed['error'], isNull);
    await app.expectShown([('Amber.Anchor.2001 is ready to watch', '')]);
    expect(atticServer.requests, hasLength(atticBefore));
    await app.reopen();
  });

  notificationTest('notifies each event once, and a tap opens its screen', (
    app,
  ) async {
    await app.allowNotifications();
    final films = Films()..imported('Old.News.1999');
    final newcomer = FakeTitle(11, 'Amber Comet');
    final approve = FakeTitle(12, 'Cinder Valley');
    final decline = FakeTitle(13, 'Granite Peak');
    final arrive = FakeTitle(14, 'Iron Harbor');
    final part = FakeTitle(41, 'Lumen Peaks', series: true);
    final seerr = FakeSeerr(
      apiKey: key,
      titles: [newcomer, approve, decline, arrive, part],
    );
    FakeRequest own(FakeTitle title) {
      title.status = MediaStatus.pending;
      return seerr.seed(title, FakeSeerr.admin);
    }

    final approved = own(approve);
    final declined = own(decline);
    final arrived = own(arrive);
    final completed = own(part);

    final filmsId = await app.connect(
      'radarr',
      'Films',
      await app.serve(films.call),
      apiKey: key,
    );
    final seerrId = await app.connect(
      'seerr',
      'Seerr',
      await app.serve(seerr.call),
      apiKey: key,
    );
    await app.subscribe(filmsId, [
      NotificationEventType.imported,
      NotificationEventType.downloadProblem,
      NotificationEventType.healthIssue,
    ]);
    await app.subscribe(seerrId, [
      NotificationEventType.pendingRequest,
      NotificationEventType.ownRequestUpdate,
    ]);
    await app.check(() => films.imported('Amber.Anchor.2001'));
    await app.expectShown([('Amber.Anchor.2001 is ready to watch', '')]);
    await app.goTo(strings.navMore);
    await app.tapNotification('Amber.Anchor.2001 is ready to watch');
    await app.waitFor(find.text('An overview of the anchor.'));
    await app.back();

    await app.check(
      () => films
        ..stuck('Brisk.Badger.2002')
        ..failed('Crimson.Compass.2003'),
    );
    await app.expectShown([
      (downloadProblem, 'Brisk.Badger.2002'),
      (downloadProblem, 'Crimson.Compass.2003'),
    ]);
    await app.goTo(strings.navMore);
    await app.tapNotification('Crimson.Compass.2003');
    await app.waitFor(find.byType(TabBar));
    expect(app.selectedTab(), strings.tabQueue);

    const problem = 'An indexer is unavailable.';
    for (final (level, title) in [
      ('warning', 'Films needs a look'),
      ('error', 'Films needs a look'),
    ]) {
      await app.check(() => films.health(level, problem));
      await app.expectShown([(title, problem)]);
      await app.goTo(strings.navMore);
      await app.tapNotification(problem);
      final details = find.byKey(const ValueKey('service-details'));
      final isOpen = find.descendant(
        of: details,
        matching: find.byIcon(Icons.expand_less),
      );
      final atTop = find.widgetWithText(FilledButton, strings.serviceChipMore);
      await app.waitFor(
        find.descendant(of: find.byType(AppBar), matching: find.text('Films')),
      );
      await app.settle();
      if (details.evaluate().isEmpty) {
        await app.reveal(details, up: atTop.evaluate().isEmpty);
      }
      if (isOpen.evaluate().isEmpty) await app.tap(details);
      await app.reveal(find.text(strings.homeHealth));
      await app.waitFor(find.textContaining(problem));
    }

    await app.check(() {
      seerr.seed(newcomer, FakeSeerr.member);
      newcomer.status = MediaStatus.pending;
      approved.status = RequestState.approved;
      approve.status = MediaStatus.processing;
      declined.status = RequestState.declined;
      decline.status = MediaStatus.unknown;
      arrived.status = RequestState.approved;
      arrive.status = MediaStatus.available;
      completed.status = RequestState.completed;
      part.status = MediaStatus.partial;
    });
    final waiting = '${newcomer.name}, requested by ${FakeSeerr.member.name}';
    await app.expectShown([
      ('New request', waiting),
      ('Request approved', approve.name),
      ('Request declined', decline.name),
      ('Now available', arrive.name),
      ('Request completed', part.name),
    ]);
    await app.goTo(strings.navMore);
    await app.tapNotification(waiting);
    await app.waitFor(find.text(seerrWords.requestsTitle));
    await app.waitFor(find.text(newcomer.name));
    await app.back();

    await app.check(() => approve.status = MediaStatus.available);
    await app.expectShown([('Now available', approve.name)]);
    await app.goTo(strings.navMore);
    await app.tapNotification(approve.name);
    await app.waitFor(find.text(seerrWords.requestsTitle));
    await app.tap(find.widgetWithText(ChoiceChip, seerrWords.filterAll));
    await app.reveal(find.text(approve.name));
    await app.back();

    await app.check(() => films.imported('Distant.Dynamo.2004'));
    await app.expectShown([('Distant.Dynamo.2004 is ready to watch', '')]);
  });

  notificationTest('says nothing of a service that cannot be reached, reports '
      'what was missed once it can, and sums up more than five events', (
    app,
  ) async {
    await app.allowNotifications();
    final films = Films();
    final first = FakeTitle(11, 'Amber Comet');
    final second = FakeTitle(12, 'Cinder Valley');
    final seerr = FakeSeerr(apiKey: key, titles: [first, second]);
    final filmsServer = await app.serve(films.call);
    final filmsId = await app.connect(
      'radarr',
      'Films',
      filmsServer,
      apiKey: key,
    );
    final seerrId = await app.connect(
      'seerr',
      'Seerr',
      await app.serve(seerr.call),
      apiKey: key,
    );
    await app.subscribe(filmsId, [
      NotificationEventType.imported,
      NotificationEventType.downloadProblem,
      NotificationEventType.healthIssue,
    ]);
    await app.subscribe(seerrId, [NotificationEventType.pendingRequest]);
    String waiting(FakeTitle title) =>
        '${title.name}, requested by ${FakeSeerr.member.name}';

    await app.check(() async {
      await filmsServer.close();
      films
        ..imported('Amber.Anchor.2001')
        ..health('error', 'The disk is full.');
      seerr.seed(first, FakeSeerr.member);
    });
    await app.expectShown([('New request', waiting(first))]);
    await dismissNotifications();

    await app.check(filmsServer.reopen);
    await app.expectShown([
      ('Amber.Anchor.2001 is ready to watch', ''),
      ('Films needs a look', 'The disk is full.'),
    ]);
    await dismissNotifications();

    await app.check(() {
      for (var i = 1; i <= 6; i++) {
        films.imported('Film.$i');
      }
      seerr.seed(second, FakeSeerr.member);
    });
    await app.expectShown([
      ('6 new events', strings.notificationSummaryBody),
      ('New request', waiting(second)),
    ]);
    await app.goTo(strings.navMore);
    await app.tapNotification(strings.notificationSummaryBody);
    await app.waitFor(find.byType(TabBar));
    expect(app.selectedTab(), strings.tabHistory);
  });

  notificationTest('checks the active profile only, which after a switch '
      'starts from what is there then', (app) async {
    await app.allowNotifications();
    final films = Films();
    final cabin = Films();
    final filmsServer = await app.serve(films.call);
    final cabinServer = await app.serve(cabin.call);
    final home = (await app.services.preferences.read()).activeProfileId!;
    final filmsId = await app.connect(
      'radarr',
      'Films',
      filmsServer,
      apiKey: key,
    );
    await app.subscribe(filmsId, [NotificationEventType.imported]);

    await app.services.profiles.createProfile('Away');
    await app.switchProfile('Away');
    await app.until(
      () async => !await Workmanager().isScheduledByUniqueName(checkName),
      'the check to be cancelled',
    );
    final cabinId = await app.connect(
      'radarr',
      'Cabin',
      cabinServer,
      apiKey: key,
    );
    await app.subscribe(cabinId, [NotificationEventType.imported]);
    films.imported('While.Home.Was.Away');
    await app.switchProfile('Default');
    await app.untilCursor(filmsId, films.newest);

    await app.stop();
    final asked = cabinServer.requests.length;
    await app.check(() {
      cabin.imported('While.Away');
      films.imported('At.Home');
    });
    await app.expectShown([('At.Home is ready to watch', '')]);
    expect(cabinServer.requests, hasLength(asked));
    await app.reopen();
    expect((await app.services.preferences.read()).activeProfileId, home);
    await dismissNotifications();

    await app.switchProfile('Away');
    await app.untilCursor(cabinId, cabin.newest);
    await app.stop();
    final atHome = filmsServer.requests.length;
    await app.check(() {
      films.imported('While.At.The.Cabin');
      cabin.imported('At.The.Cabin');
    });
    await app.expectShown([('At.The.Cabin is ready to watch', '')]);
    expect(filmsServer.requests, hasLength(atHome));
  });
}

void notificationTest(
  String description,
  Future<void> Function(AppHarness app) body,
) => appTest(
  description,
  (app) async {
    await Workmanager().cancelAll();
    await dismissNotifications();
    try {
      await app.leaveEarlierTap();
      await body(app);
      await app.until(
        () async => !app.tester.platformDispatcher.semanticsEnabled,
        'the host to have let go of the screen',
      );
    } finally {
      await Workmanager().cancelAll();
      await dismissNotifications();
    }
  },
  inAppData: true,
  timeout: const Duration(minutes: 8),
);

AndroidFlutterLocalNotificationsPlugin get _system =>
    FlutterLocalNotificationsPlugin()
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()!;

Future<List<ActiveNotification>> _active() async => [
  for (final notification in await _system.getActiveNotifications())
    if (notification.title != null && notification.channelId != null)
      notification,
];

Future<bool> allowedBySystem() async =>
    await _system.areNotificationsEnabled() ?? false;

Future<List<Shown>> shownNotifications() async => [
  for (final notification in await _active())
    (notification.title!, notification.body ?? ''),
];

Future<void> dismissNotifications({Set<String> except = const {}}) async {
  for (final notification in await _active()) {
    if (!except.contains(notification.body) &&
        !except.contains(notification.title)) {
      await FlutterLocalNotificationsPlugin().cancel(id: notification.id!);
    }
  }
}

class Films {
  Films() {
    _publish();
  }

  final _server = fakeRadarr(apiKey: key, movies: ['Amber Anchor']);
  final _events = <Map<String, Object?>>[];
  var _next = 0;

  int get newest => _next;

  Reply call(ReceivedRequest request) => _server.call(request);

  void imported(String title) => _event(title, 'downloadFolderImported');

  void failed(String title) => _event(title, 'downloadFailed');

  void stuck(String title) {
    final queue = [
      {
        ...halfDoneDownload(title),
        'status': 'completed',
        'trackedDownloadStatus': 'warning',
        'trackedDownloadState': 'importPending',
        'sizeleft': 0,
        'downloadId': 'download-$title',
      },
    ];
    _server.answers['queue'] = page(queue);
    _server.answers['queue/details'] = queue;
  }

  void health(String level, String message) {
    _server.answers['health'] = [
      {'source': 'IndexerStatusCheck', 'type': level, 'message': message},
    ];
  }

  void _event(String title, String type) {
    final id = ++_next;
    _events.add({
      'id': id,
      'movieId': 1,
      'eventType': type,
      'sourceTitle': title,
      'downloadId': 'download-$title',
      'date': DateTime.utc(2026).add(Duration(minutes: id)).toIso8601String(),
    });
    _publish();
  }

  void _publish() {
    _server.answers['history'] = page(_events.reversed.toList());
    _server.answers['history/since'] = _events.reversed.toList();
    _server.answers['movie/1'] = {
      'id': 1,
      'title': 'Amber Anchor',
      'sortTitle': 'amber anchor',
      'year': 2001,
      'overview': 'An overview of the anchor.',
      'monitored': true,
      'hasFile': true,
      'isAvailable': true,
    };
  }
}

extension on AppHarness {
  Future<void> leaveEarlierTap() async {
    final launch = await FlutterLocalNotificationsPlugin()
        .getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      await waitFor(find.text(strings.instanceRemoved));
      await back();
    }
  }

  Future<void> reopen() async {
    await start();
    await leaveEarlierTap();
  }

  Future<void> until(
    Future<bool> Function() condition,
    String reason, {
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final end = DateTime.now().add(timeout);
    while (!await condition()) {
      if (DateTime.now().isAfter(end)) {
        fail('Waited ${timeout.inSeconds} s for $reason');
      }
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> allowNotifications() async {
    if (await allowedBySystem()) return;
    askHost(HostAction.allow);
    await until(allowedBySystem, 'notifications to be allowed');
  }

  Future<void> answerQuestion(
    HostAction action,
    Future<void> Function() open,
  ) async {
    final states = <AppLifecycleState>[];
    final listener = AppLifecycleListener(onStateChange: states.add);
    try {
      askHost(action);
      await open();
      await until(
        () async =>
            states.contains(AppLifecycleState.inactive) &&
            states.last == AppLifecycleState.resumed,
        'the system\'s question to have been shown and answered',
      );
    } finally {
      listener.dispose();
    }
    await settle();
  }

  Future<void> leaveApp(HostAction action, Future<void> Function() open) async {
    final states = <AppLifecycleState>[];
    final listener = AppLifecycleListener(onStateChange: states.add);
    askHost(action);
    await open();
    await until(
      () async =>
          states.contains(AppLifecycleState.hidden) &&
          states.last == AppLifecycleState.resumed,
      'the system settings to have been opened and left',
    );
    listener.dispose();
    await settle();
  }

  Future<void> check(FutureOr<void> Function() happen) async {
    final periodic = WorkmanagerCheck();
    await periodic.cancel();
    await wait(const Duration(seconds: 3));
    await happen();
    await periodic.schedule();
  }

  Future<void> wait(Duration time) async {
    final end = DateTime.now().add(time);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<Map<String, Object?>> probeInBackground() async {
    Map<String, Object?>? report;
    final server = await serve((request) {
      report = jsonDecode(request.body) as Map<String, Object?>;
      return const Reply(204);
    });
    await Workmanager().cancelAll();
    await Workmanager().initialize(probeBackgroundEngine);
    await Workmanager().registerOneOffTask(
      'probe-${server.port}',
      'probe',
      inputData: {'report': server.address},
    );
    await until(() async => report != null, 'the background engine to report');
    return report!;
  }

  Future<void> expectShown(List<Shown> expected) async {
    var shown = <Shown>[];
    final end = DateTime.now().add(const Duration(seconds: 60));
    while (!expected.every(shown.contains) && DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
      shown = await shownNotifications();
    }
    await wait(const Duration(seconds: 3));
    expect(await shownNotifications(), unorderedEquals(expected));
  }

  Future<void> tapNotification(String text) async {
    await dismissNotifications(except: {text});
    await untilAlone(text);
    askHost(HostAction.tapNotification, text);
    await until(
      () async => (await _active()).every(
        (shown) => shown.body != text && shown.title != text,
      ),
      'the notification to be tapped',
    );
    await until(
      () async => tester.binding.lifecycleState == AppLifecycleState.resumed,
      'the app to be on top',
    );
    await settle();
  }

  Future<void> untilAlone(
    String text, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      final all = await _system.getActiveNotifications();
      if (all.length == 1 &&
          (all.single.body == text || all.single.title == text)) {
        return;
      }
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> openNotificationSettings() async {
    await goTo(strings.navMore);
    await goTo(strings.navMore);
    await tap(find.widgetWithText(ListTile, strings.moreSettings));
    final row = find.widgetWithText(ListTile, strings.notificationSettings);
    await reveal(row);
    await tap(row);
    await waitFor(find.text(strings.choicesMore));
  }

  Future<void> openByService() async {
    await reveal(find.text(strings.choicesMore));
    await tap(find.text(strings.choicesMore));
  }

  Finder toggle(String id, String label) => find.descendant(
    of: find.byKey(ValueKey(id)),
    matching: find.widgetWithText(SwitchListTile, label),
  );

  bool isOn(String id, String label) =>
      tester.widget<SwitchListTile>(toggle(id, label)).value;

  Future<Map<String, Set<NotificationEventType>>> subscriptions() =>
      services.notifications.engine.watchSubscriptions().first;

  Future<void> subscribe(String id, List<NotificationEventType> types) async {
    for (final type in types) {
      await services.notifications.engine.subscribe(
        services.registry.scope!.instance(id)!,
        type,
      );
      await untilBaseline(id, type);
    }
  }

  Future<List<String>> baselines() async {
    final database = services.database;
    return [
      for (final marker in await database.select(database.eventMarkers).get())
        '${marker.instanceId} ${marker.eventType}',
    ];
  }

  Future<void> untilBaseline(String id, NotificationEventType type) => until(
    () async => (await baselines()).contains('$id ${type.name}'),
    'the baseline of ${type.name}',
  );

  Future<void> untilCursor(String id, int newest) => until(() async {
    final database = services.database;
    final markers = await database.select(database.eventMarkers).get();
    return markers.any(
      (marker) =>
          marker.instanceId == id &&
          marker.eventType == NotificationEventType.imported.name &&
          marker.lastSeenCursor != null &&
          (jsonDecode(marker.lastSeenCursor!) as Map)['id'] == newest,
    );
  }, 'the imports of $id to be seen up to $newest');

  String? selectedTab() {
    final bar = tester.widget<TabBar>(find.byType(TabBar));
    final controller = DefaultTabController.of(
      tester.element(find.byType(TabBar)),
    );
    return (bar.tabs[controller.index] as Tab).text;
  }
}
