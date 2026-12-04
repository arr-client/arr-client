/// User story 12, "Be told when something happens" (spec.md), in the running
/// app on a device, against servers that the test runs on the device itself.
///
/// The checks are the app's own, run by Android's WorkManager in an engine
/// without a screen, and what they show is read back from the system. The app
/// therefore stores where an installed app does, which is where they look.
///
/// Android's own screens (the permission question, the notification settings
/// and the notification shade) are driven by the host (support/host.dart), so
/// run this file by `.github/scripts/integration_host.py`, on a device where
/// the app is not installed. The tests run in the order written: the first
/// needs the permission never to have been asked for, which the host makes true
/// before every run of the file (it resets the permissions), so that a run after
/// another on the same device, or a retry, starts as the first does.
///
/// Scenario 4 is shown with a refused permission. Revoking a granted one cannot
/// be: Android then ends the app's process, and with it the test. What the app
/// reads afterwards, at its next start, is what it reads after a refusal.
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

/// WorkManager's name of the app's periodic check (periodic_check.dart).
const checkName = 'notification-check';

const downloadProblem = 'Download needs attention';

/// The title and the text of a notification.
typedef Shown = (String, String);

/// Runs in WorkManager's engine, which has no screen, as the app's own check
/// does, and tells the server at `report` what could be read there.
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
      // A plugin of the app's own: only a registered one answers here.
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

  // Scenarios 1 and 4.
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

    // Everything is off, and nothing is scheduled.
    await app.openNotificationSettings();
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

    // Turning one on asks the system's question. Refused.
    await app.reveal(app.toggle(filmsId, strings.notifyImported));
    // The host answers the question, and the test goes on only once it has
    // been shown and answered.
    await app.answerQuestion(
      HostAction.refusePermission,
      () => app.tap(app.toggle(filmsId, strings.notifyImported)),
    );
    // For that service and event only, of which what is there is taken as seen.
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

    // The screen explains delivery, and says that nothing can be shown.
    await app.reveal(find.text(strings.deliveryPeriodic), up: true);
    expect(find.text(strings.deliveryDelayed), findsOneWidget);
    await app.reveal(find.text(strings.notificationsNotAllowed), up: true);
    expect(find.text(strings.notificationsBlockedAbout), findsOneWidget);
    expect(app.button(strings.notificationsOpenSettings), findsOneWidget);
    expect(app.button(strings.notificationsAllow), findsOneWidget);

    // The check, in an engine without a screen, reads that too: it asks the
    // servers nothing, so that what happens now is still new later.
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

    // The offered system settings open, and there the user allows them.
    await app.openNotificationSettings();
    await app.leaveApp(
      HostAction.allowInSystemSettings,
      () => app.tap(app.button(strings.notificationsOpenSettings)),
    );
    await app.waitFor(find.text(strings.notificationsAllowed));
    expect(find.text(strings.notificationsNotAllowed), findsNothing);

    // The same engine now reads that they are allowed, and checks.
    await app.stop();
    final atticBefore = atticServer.requests.length;
    final allowed = await app.probeInBackground();
    expect(allowed['allowed'], isTrue);
    expect(allowed['checked'], isTrue);
    expect(allowed['error'], isNull);
    await app.expectShown([('Imported', 'Amber.Anchor.2001')]);
    // Nothing is asked of the service that has nothing turned on.
    expect(atticServer.requests, hasLength(atticBefore));
    await app.reopen();
  });

  // Scenario 2.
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
    // The administrator's own, whose key the app uses.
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
    // An import. What was there at the subscription is not news.
    await app.check(() => films.imported('Amber.Anchor.2001'));
    await app.expectShown([('Imported', 'Amber.Anchor.2001')]);
    await app.goTo(strings.navMore);
    await app.tapNotification('Amber.Anchor.2001');
    await app.waitFor(find.text('An overview of the anchor.'));
    await app.back();

    // A download that needs attention, and one that failed.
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

    // A new health problem, and the same one grown worse.
    const problem = 'An indexer is unavailable.';
    for (final (level, title) in [
      ('warning', 'Server warning'),
      ('error', 'Server error'),
    ]) {
      await app.check(() => films.health(level, problem));
      await app.expectShown([(title, problem)]);
      await app.goTo(strings.navMore);
      await app.tapNotification(problem);
      await app.waitFor(find.text(strings.homeHealth));
      await app.waitFor(find.textContaining(problem));
    }

    // A request to approve, and what became of the user's own: approved,
    // declined, available, and complete while the series is only partly there.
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

    // Of one of the user's own, the next thing to happen.
    await app.check(() => approve.status = MediaStatus.available);
    await app.expectShown([('Now available', approve.name)]);
    await app.goTo(strings.navMore);
    await app.tapNotification(approve.name);
    await app.waitFor(find.text(seerrWords.requestsTitle));
    await app.waitFor(find.text(approve.name));
    await app.back();

    // Nothing so far is news again, though the server still reports it all.
    await app.check(() => films.imported('Distant.Dynamo.2004'));
    await app.expectShown([('Imported', 'Distant.Dynamo.2004')]);
  });

  // Scenario 3.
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

    // What the other service has shows that the check has run.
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
      ('Imported', 'Amber.Anchor.2001'),
      ('Server error', 'The disk is full.'),
    ]);
    await dismissNotifications();

    // Six of one service are one summary; the other's one stays by itself.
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

  // Scenario 5.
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
    // Nothing of this profile is turned on, so nothing is scheduled.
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
    // Going back to a profile starts it over.
    films.imported('While.Home.Was.Away');
    await app.switchProfile('Default');
    await app.untilCursor(filmsId, films.newest);

    // While the other profile is not active, its server is not asked.
    await app.stop();
    final asked = cabinServer.requests.length;
    await app.check(() {
      cabin.imported('While.Away');
      films.imported('At.Home');
    });
    await app.expectShown([('Imported', 'At.Home')]);
    expect(cabinServer.requests, hasLength(asked));
    await app.reopen();
    expect((await app.services.preferences.read()).activeProfileId, home);
    await dismissNotifications();

    // Switched to, it starts from what is there: that import is not news.
    await app.switchProfile('Away');
    await app.untilCursor(cabinId, cabin.newest);
    await app.stop();
    final atHome = filmsServer.requests.length;
    await app.check(() {
      films.imported('While.At.The.Cabin');
      cabin.imported('At.The.Cabin');
    });
    await app.expectShown([('Imported', 'At.The.Cabin')]);
    expect(filmsServer.requests, hasLength(atHome));
  });
}

/// A test of the app with nothing scheduled or shown before and after.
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
      // While the host reads the screen, the app has its semantics on, which
      // a test must not end with.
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
  // The system may add one of its own that stands for a group.
  for (final notification in await _system.getActiveNotifications())
    if (notification.title != null && notification.channelId != null)
      notification,
];

/// Whether the system lets the app show notifications. Not read through
/// [LocalNotifications], whose `initialize` would take the taps from the
/// running app.
Future<bool> allowedBySystem() async =>
    await _system.areNotificationsEnabled() ?? false;

/// What the system shows of the app's notifications.
Future<List<Shown>> shownNotifications() async => [
  for (final notification in await _active())
    (notification.title!, notification.body ?? ''),
];

/// Takes away the app's notifications, but those whose text is in [except].
Future<void> dismissNotifications({Set<String> except = const {}}) async {
  for (final notification in await _active()) {
    if (!except.contains(notification.body)) {
      await FlutterLocalNotificationsPlugin().cancel(id: notification.id!);
    }
  }
}

/// A Radarr with one movie, whose history, queue and health a test adds to.
class Films {
  Films() {
    _publish();
  }

  final _server = fakeRadarr(apiKey: key, movies: ['Amber Anchor']);
  final _events = <Map<String, Object?>>[];
  var _next = 0;

  /// The id of the newest event.
  int get newest => _next;

  Reply call(ReceivedRequest request) => _server.call(request);

  void imported(String title) => _event(title, 'downloadFolderImported');

  void failed(String title) => _event(title, 'downloadFailed');

  /// A download that needs attention.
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

  /// The one health problem, as [level].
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
  /// Android goes on saying that the activity, which the tests share, was
  /// started by the notification an earlier one tapped, so this test's app
  /// follows it too, to a service that is gone. Leaves that page.
  Future<void> leaveEarlierTap() async {
    final launch = await FlutterLocalNotificationsPlugin()
        .getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      await waitFor(find.text(strings.instanceRemoved));
      await back();
    }
  }

  /// Starts the app again after [AppHarness.stop].
  Future<void> reopen() async {
    await start();
    await leaveEarlierTap();
  }

  /// Draws frames until [condition] holds.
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

  /// Has the system's question, which [open] brings up, answered by [action],
  /// and waits until it has been: while it is up the app is not in focus, and
  /// it is again once it is gone.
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

  /// Has leaving the app to the system's settings, which [open] does, answered
  /// by [action], and waits to be back.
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

  /// Does what [happen] does on the servers, then has the app's own periodic
  /// check run now, as the system does at its first period. It has run once
  /// what it shows is there.
  Future<void> check(FutureOr<void> Function() happen) async {
    final periodic = WorkmanagerCheck();
    await periodic.cancel();
    // A run already under way ends first, so that it does not take what is
    // about to happen and be cancelled before it has shown it.
    await wait(const Duration(seconds: 3));
    await happen();
    await periodic.schedule();
  }

  /// Draws frames for [time].
  Future<void> wait(Duration time) async {
    final end = DateTime.now().add(time);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Runs [probeBackgroundEngine] and gives what it reports.
  Future<Map<String, Object?>> probeInBackground() async {
    Map<String, Object?>? report;
    final server = await serve((request) {
      report = jsonDecode(request.body) as Map<String, Object?>;
      return const Reply(204);
    });
    // The periodic check is cancelled, so that it does not run in this one's
    // place; the app schedules it again when it starts.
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

  /// Waits for the system to show [expected] and nothing else.
  Future<void> expectShown(List<Shown> expected) async {
    var shown = <Shown>[];
    final end = DateTime.now().add(const Duration(seconds: 60));
    while (!expected.every(shown.contains) && DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
      shown = await shownNotifications();
    }
    // Those of one check are shown together; any more would be here by now.
    await wait(const Duration(seconds: 3));
    expect(await shownNotifications(), unorderedEquals(expected));
  }

  /// Taps, in the system's shade, the notification that shows [text], after
  /// taking the others away: the system folds several into a group, where a tap
  /// only opens the app.
  Future<void> tapNotification(String text) async {
    await dismissNotifications(except: {text});
    await untilAlone(text);
    askHost(HostAction.tapNotification, text);
    // A tapped one is taken away by the system.
    await until(
      () async => (await _active()).every((shown) => shown.body != text),
      'the notification to be tapped',
    );
    await until(
      () async => tester.binding.lifecycleState == AppLifecycleState.resumed,
      'the app to be on top',
    );
    await settle();
  }

  /// Draws frames until (for at most [timeout]) the system lists
  /// nothing of the app's but the notification that shows [text]: the others
  /// taken away are gone, and with them the group that the system made of
  /// several, whose summary opens the app without the payload of a notification
  /// and takes the whole group away. Cancelling is asynchronous, so a tap right
  /// after it can land on that summary. It goes on after [timeout] all the same,
  /// for the system may keep a summary of its own for one notification.
  Future<void> untilAlone(
    String text, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      final all = await _system.getActiveNotifications();
      if (all.length == 1 && all.single.body == text) return;
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> openNotificationSettings() async {
    await goTo(strings.navMore);
    await goTo(strings.navMore);
    await tap(find.widgetWithText(ListTile, strings.moreSettings));
    await tap(find.widgetWithText(ListTile, strings.notificationSettings));
    await waitFor(find.text(strings.deliveryTitle));
  }

  /// The switch for [label] of the service [id].
  Finder toggle(String id, String label) => find.descendant(
    of: find.byKey(ValueKey(id)),
    matching: find.widgetWithText(SwitchListTile, label),
  );

  bool isOn(String id, String label) =>
      tester.widget<SwitchListTile>(toggle(id, label)).value;

  Future<Map<String, Set<NotificationEventType>>> subscriptions() =>
      services.notifications.engine.watchSubscriptions().first;

  /// Subscribes, as the switches of the settings do, which the first test uses.
  Future<void> subscribe(String id, List<NotificationEventType> types) async {
    for (final type in types) {
      await services.notifications.engine.subscribe(
        services.registry.scope!.instance(id)!,
        type,
      );
      await untilBaseline(id, type);
    }
  }

  /// What has been taken as seen: a service and an event type each.
  Future<List<String>> baselines() async {
    final database = services.database;
    return [
      for (final marker in await database.select(database.eventMarkers).get())
        '${marker.instanceId} ${marker.eventType}',
    ];
  }

  /// Waits until what is there now has been taken as seen.
  Future<void> untilBaseline(String id, NotificationEventType type) => until(
    () async => (await baselines()).contains('$id ${type.name}'),
    'the baseline of ${type.name}',
  );

  /// Waits until the imports of [id] are seen up to the event [newest].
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

  /// The label of the selected tab of the screen.
  String? selectedTab() {
    final bar = tester.widget<TabBar>(find.byType(TabBar));
    final controller = DefaultTabController.of(
      tester.element(find.byType(TabBar)),
    );
    return (bar.tabs[controller.index] as Tab).text;
  }
}
