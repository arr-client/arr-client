/// The check as WorkManager's isolate runs it: with services of its own over
/// the same stored data as the app's (spec story 12, research R12).
library;

import 'dart:io';
import 'dart:ui';

import 'package:arr_client/app/background/background_check.dart';
import 'package:arr_client/app/background/notification_channel_id.dart';
import 'package:arr_client/app/composition.dart';
import 'package:core/core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';
import 'support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The app and the check each open the database, as on a device.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory directory;
  late FakeReports reports;
  late ReportingModule module;
  late MemorySecrets secrets;
  late FakeNotifications notifications;
  late FakeCheck scheduler;
  late AppServices app;
  late String id;
  var started = 0;

  Future<AppServices> services({bool inBackground = false}) =>
      AppServices.start(
        database: NativeDatabase(File('${directory.path}/db.sqlite')),
        secrets: secrets,
        connectivity: FakeConnectivity(),
        localNetwork: FakePermission(),
        cacheDirectory: () async => directory,
        modules: [module],
        periodicCheck: inBackground ? FakeCheck() : scheduler,
        inBackground: inBackground,
      );

  Future<void> check() => runBackgroundCheck(
    notifications: notifications,
    start: () {
      started++;
      return services(inBackground: true);
    },
    locales: const [Locale('en')],
  );

  Future<String> add(String name) async {
    final added = await app.profiles.addInstance(
      (await app.preferences.read()).activeProfileId!,
      InstanceDraft(
        name: name,
        serviceType: module.id,
        url: Uri.parse('http://server.invalid/$name'),
        authKind: AuthKind.apiKey,
        probe: module.snapshot,
      ),
      credential: const Credential(apiKey: 'zq-key-0123456789'),
    );
    await app.registry.refresh();
    return (added as Ok<Instance, RuleViolation>).value.id;
  }

  Future<void> subscribe(NotificationEventType type) => app.notifications.engine
      .subscribe(app.registry.scope!.instance(id)!, type);

  Future<void> until(bool Function() done) async {
    for (var i = 0; i < 1000 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(done(), isTrue);
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('arr_background');
    addTearDown(() => directory.delete(recursive: true));
    reports = FakeReports();
    module = ReportingModule(reports);
    secrets = MemorySecrets();
    notifications = FakeNotifications();
    scheduler = FakeCheck();
    started = 0;
    app = await services();
    addTearDown(() => app.close());
    id = await add('Films');
    // The app's own probe of it, so that it is not counted below.
    await until(
      () => app.registry.scope?.instance(id)?.connection is ConnectionOnline,
    );
  });

  test('while notifications are not allowed nothing is read', () async {
    await subscribe(NotificationEventType.imported);
    reports.imported(id, 'A.Film');
    notifications.isAllowed = false;
    final reads = reports.reads;

    await check();

    expect(started, 0);
    expect(reports.reads, reads);
    expect(notifications.shown, isEmpty);

    // And what happened meanwhile is still new.
    notifications.isAllowed = true;
    await check();
    expect(notifications.shown.map((shown) => shown.body), ['A.Film']);
  });

  // Hand-made record: Radarr 7.0.3.10918 sends the key as the message.
  test('words a health problem sent as a key as a sentence', () async {
    await subscribe(NotificationEventType.healthIssue);
    reports.issues.addAll(const [
      HealthIssue(
        source: 'DownloadClientStatusCheck',
        level: HealthLevel.error,
        message: 'DownloadClientStatusCheckAllClientMessage',
      ),
      HealthIssue(
        source: 'DownloadClientSortingCheck',
        level: HealthLevel.warning,
        message: 'DownloadClientSortingCheckMessage',
      ),
      HealthIssue(
        source: 'SomeFutureCheck',
        level: HealthLevel.warning,
        message: 'SomeFutureCheckMessage',
      ),
    ]);

    await check();

    expect(notifications.shown.map((n) => n.body), [
      'All download clients are unavailable due to failures.',
      "A download client has sorting enabled for the app's category. "
          'Disable sorting in the download client to avoid import problems.',
      'The server reports a problem (SomeFutureCheck)\nSomeFutureCheckMessage',
    ]);
  });

  test('shows what is new once, and probes nothing', () async {
    await subscribe(NotificationEventType.imported);
    await subscribe(NotificationEventType.healthIssue);
    reports
      ..imported(id, 'A.Film', item: 12)
      ..issues.add(
        const HealthIssue(
          source: 'Disk',
          level: HealthLevel.error,
          message: 'The disk is full.',
        ),
      );
    final probes = module.probes;

    await check();

    final shown = [...notifications.shown]
      ..sort((a, b) => a.channel.index.compareTo(b.channel.index));
    expect(shown.map((n) => (n.channel, n.title, n.body, n.instanceName)), [
      (NotificationChannelId.imported, 'Imported', 'A.Film', 'Films'),
      (
        NotificationChannelId.healthIssue,
        'Server error',
        'The disk is full.',
        'Films',
      ),
    ]);
    expect(shown.map((n) => n.payload), [
      '/instances/$id/open/item?kind=movie&item=12',
      '/instances/$id/open/home',
    ]);
    expect(shown.map((n) => n.id).toSet(), hasLength(2));
    expect(
      notifications.channels.map((channel) => channel.id),
      NotificationChannelId.values,
    );
    expect(module.probes, probes);

    notifications.shown.clear();
    await check();
    expect(notifications.shown, isEmpty);
  });

  test('more than five events are one notification', () async {
    await subscribe(NotificationEventType.imported);
    for (var i = 0; i < 6; i++) {
      reports.imported(id, 'Film.$i');
    }

    await check();

    expect(notifications.shown.single.title, '6 new events');
    expect(notifications.shown.single.channel, NotificationChannelId.summary);
    expect(notifications.shown.single.payload, '/instances/$id/open/overview');
  });

  test('is scheduled while there is something to check', () async {
    await until(() => scheduler.calls.isNotEmpty);
    expect(scheduler.isScheduled, isFalse);

    await subscribe(NotificationEventType.imported);
    await until(() => scheduler.isScheduled);

    // Again at the next launch, as the system may have dropped it.
    await app.close();
    scheduler.calls.clear();
    app = await services();
    await until(() => scheduler.isScheduled);

    await app.notifications.engine.unsubscribe(
      id,
      NotificationEventType.imported,
    );
    await until(() => !scheduler.isScheduled);
  });

  test('an instance enabled again starts from what is there then', () async {
    await subscribe(NotificationEventType.imported);
    Future<void> setEnabled(bool enabled) async {
      await app.profiles.updateInstance(
        id,
        InstanceDraft(
          name: 'Films',
          serviceType: module.id,
          url: Uri.parse('http://server.invalid/Films'),
          authKind: AuthKind.apiKey,
          enabled: enabled,
          probe: module.snapshot,
        ),
      );
      await app.registry.refresh();
    }

    await setEnabled(false);
    reports.imported(id, 'While.Disabled');
    final reads = reports.reads;
    await setEnabled(true);
    await until(() => reports.reads > reads);
    // Only the reading is observed; the marker is stored after it.
    await Future<void>.delayed(const Duration(milliseconds: 100));

    await check();

    expect(notifications.shown, isEmpty);
  });

  test('an activated profile starts from what is there then', () async {
    await subscribe(NotificationEventType.imported);
    final home = (await app.preferences.read()).activeProfileId!;
    final away = (await app.profiles.createProfile(
      'Away',
    ) as Ok<Profile, RuleViolation>).value.id;
    await app.registry.switchTo(away);
    await until(() => scheduler.calls.isNotEmpty && !scheduler.isScheduled);

    reports.imported(id, 'While.Away');
    await check();
    expect(notifications.shown, isEmpty);

    final reads = reports.reads;
    await app.registry.switchTo(home);
    await until(() => reports.reads > reads);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await until(() => scheduler.isScheduled);

    await check();
    expect(notifications.shown, isEmpty);
  });
}
