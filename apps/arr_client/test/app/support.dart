/// The app's services over a database in memory, with modules that need no
/// server.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:arr_client/app/app.dart';
import 'package:arr_client/app/background/device_notifications.dart';
import 'package:arr_client/app/background/periodic_check.dart';
import 'package:arr_client/app/composition.dart';
import 'package:arr_client/app/lock/device_lock.dart';
import 'package:arr_client/app/platform/text_sharer.dart';
import 'package:arr_client/features/settings/backup/setup_documents.dart';
import 'package:core/core.dart';
import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_library.dart';

class MemorySecrets implements SecretStore {
  final values = <String, String>{};

  /// A delete under way waits for this.
  Completer<void>? deleting;

  /// What deleting throws, if anything.
  Exception? deleteFailure;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async {
    await deleting?.future;
    if (deleteFailure case final failure?) throw failure;
    values.remove(key);
  }
}

/// Keeps what would have gone to the share sheet.
class FakeSharer implements TextSharer {
  final shared = <String>[];

  /// What sharing throws, if anything.
  Exception? failure;

  @override
  Future<void> share(String text) async {
    if (failure case final failure?) throw failure;
    shared.add(text);
  }
}

/// A device whose answers a test gives.
class FakeDeviceLock implements DeviceLock {
  /// The words of every authentication asked for.
  final asked = <LockPrompt>[];

  /// What the next authentication answers; null waits for [answer].
  LockAnswer? next;

  Completer<LockAnswer>? _asking;

  /// How long the app was away, whenever asked.
  Duration? away = Duration.zero;

  /// Whether the window is protected, as at the start of the app.
  var protected = true;

  var uncovered = 0;
  var left = 0;
  var restarted = 0;

  /// A change passed before the app was started, handed out once.
  AppLock? passedChange;

  void answer(LockAnswer answer) => _asking!.complete(answer);

  @override
  Future<LockAnswer> authenticate(LockPrompt prompt, {AppLock? change}) {
    asked.add(prompt);
    if (next case final answer?) return Future.value(answer);
    return (_asking = Completer()).future;
  }

  @override
  Future<void> protect({required bool on}) async => protected = on;

  @override
  Future<Duration?> awayFor() async => away;

  @override
  Future<void> uncover({bool keepTime = false}) async => uncovered++;

  @override
  Future<AppLock?> takePassedChange() async {
    final change = passedChange;
    passedChange = null;
    return change;
  }

  @override
  Future<void> restart() async => restarted++;

  @override
  Future<void> leave() async => left++;
}

/// Setup files kept in memory instead of where the user puts them.
class FakeDocuments implements SetupDocuments {
  /// What was saved, by name.
  final saved = <String, Uint8List>{};

  /// What the user chooses next; null is nothing.
  Uint8List? chosen;

  /// Whether the user chooses a place to save to.
  var accepts = true;

  /// What either throws, if anything.
  Exception? failure;

  /// A save under way waits for this.
  Completer<void>? saving;

  @override
  Future<bool> save(String name, Uint8List bytes) async {
    await saving?.future;
    if (failure case final failure?) throw failure;
    if (accepts) saved[name] = bytes;
    return accepts;
  }

  /// An open under way waits for this, as while the user chooses.
  Completer<void>? opening;

  @override
  Future<Uint8List?> open() async {
    await opening?.future;
    if (failure case final failure?) throw failure;
    return chosen;
  }
}

class FakeConnectivity implements NetworkConnectivity {
  @override
  Future<NetworkStatus> current() async =>
      const NetworkStatus({NetworkTransport.wifi});

  @override
  Stream<NetworkStatus> get changes => const Stream.empty();
}

class FakePermission implements LocalNetworkPermission {
  @override
  Future<LocalNetworkPermissionState> status(String host) async =>
      LocalNetworkPermissionState.notRequired;

  @override
  Future<LocalNetworkPermissionState> request(String host) async =>
      LocalNetworkPermissionState.notRequired;
}

class _Request implements RequestProvider {
  _Request(this.instanceId, this.module);

  final String instanceId;
  final String module;

  @override
  Stream<RequestSend> get sends => const Stream.empty();

  @override
  ServiceResult<ResultPage<MediaRequest>> list({
    int page = 1,
    bool pendingOnly = false,
    bool ownOnly = false,
  }) async => const Ok(ResultPage(items: [], page: 1, hasMore: false));

  @override
  ModuleRoute requestsRoute() =>
      ModuleRoute(instanceId: instanceId, path: '$module/items/requests');

  @override
  ModuleRoute issuesRoute() =>
      ModuleRoute(instanceId: instanceId, path: '$module/items/issues');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Discovery implements DiscoveryProvider {
  _Discovery(this.instanceId, this.path);

  final String instanceId;
  final String path;

  @override
  ModuleRoute entryRoute() => ModuleRoute(instanceId: instanceId, path: path);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Subtitles implements SubtitleProvider {
  _Subtitles(this.instanceId);

  final String instanceId;

  @override
  ModuleRoute entryRoute() =>
      ModuleRoute(instanceId: instanceId, path: 'subtitles/browse');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A service whose probe always finds [offers].
class FakeModule implements ServiceModule {
  FakeModule(
    this.id, {
    required this.offers,
    this.itemKind = MediaKind.movie,
    this.permissions = const {},
    this.library,
    this.sessionHandler,
    this.category = ModuleCategory.movies,
  });

  @override
  final String id;

  final Set<CapabilityKind> offers;
  final MediaKind itemKind;
  final Set<ServicePermission> permissions;
  final ModuleCategory category;

  /// The library of an instance; without it an empty one.
  final LibraryProvider Function(InstanceContext context)? library;

  /// How a probe goes instead of succeeding.
  ServiceFailure? failure;

  /// Whether a probe finds a version newer than tested.
  var newerThanTested = false;

  /// A probe under way waits for this.
  Completer<void>? gate;

  /// How many probes were started.
  var probes = 0;

  /// What a saved instance of this service was last found to offer.
  ProbeSnapshot get snapshot => ProbeSnapshot(
    product: id,
    version: '1',
    capabilities: offers,
    permissions: permissions,
  );

  @override
  ModuleDescriptor get descriptor => ModuleDescriptor(
    displayName: id,
    icon: Icons.dns,
    category: category,
    authKinds: const [AuthKind.apiKey],
    apiKeyHeader: const ApiKeyHeader('X-Api-Key'),
    defaultPort: 80,
    minimumVersion: '1',
    testedVersion: '1',
  );

  @override
  final SessionHandler? sessionHandler;

  @override
  ServiceResult<ProbeResult> probe(InstanceContext context) async {
    probes++;
    await gate?.future;
    if (failure case final failure?) return Err(failure);
    return Ok(
      ProbeResult(
        product: id,
        version: '1',
        newerThanTested: newerThanTested,
        session: SessionInfo(permissions: permissions),
      ),
    );
  }

  @override
  Set<CapabilityKind> capabilitiesFor(
    ProbeResult probe,
    SessionInfo? session,
  ) => offers;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LibraryProvider) =>
        library?.call(context) ?? FakeLibrary(itemKind: itemKind),
      const (RequestProvider) => _Request(context.instance.id, id),
      const (DiscoveryProvider) => _Discovery(
        context.instance.id,
        '$id/items/discover',
      ),
      const (SubtitleProvider) => _Subtitles(context.instance.id),
      _ => null,
    };
    return found as T?;
  }

  @override
  List<ModuleScreen> routes() => [
    ModuleScreen(
      path: '$id/items/:itemId',
      builder: (context, instance, parameters) => Scaffold(
        body: Text(
          '${instance.instance.name} item ${parameters['itemId']} '
          '${parameters['from']}',
        ),
      ),
    ),
  ];
}

final movies = FakeModule(
  'movies',
  offers: {
    CapabilityKind.library,
    CapabilityKind.lookup,
    CapabilityKind.queue,
    CapabilityKind.history,
  },
);

final series = FakeModule(
  'series',
  itemKind: MediaKind.series,
  offers: {CapabilityKind.library, CapabilityKind.calendar},
);

final subtitles = FakeModule('subtitles', offers: {CapabilityKind.subtitle});

final downloads = FakeModule(
  'downloads',
  offers: {CapabilityKind.downloadProgress},
);

/// A running app without a device.
class TestApp {
  TestApp._(
    this.services,
    this.sharer,
    this.documents,
    this.secrets,
    this.deviceLock,
  );

  final AppServices services;

  final FakeSharer sharer;

  final FakeDocuments documents;

  final MemorySecrets secrets;

  final FakeDeviceLock deviceLock;

  static Future<TestApp> start(
    WidgetTester tester, {
    Iterable<ServiceModule>? modules,
    LocalNetworkPermission? localNetwork,
    Future<Directory> Function()? cacheDirectory,
    DeviceNotifications notifications = const NoNotifications(),
    PeriodicCheck periodicCheck = const NoPeriodicCheck(),
    FakeDeviceLock? deviceLock,
    // Used by the app instead of [deviceLock].
    DeviceLock? device,
    QueryExecutor? database,
  }) async {
    final sharer = FakeSharer();
    final documents = FakeDocuments();
    final secrets = MemorySecrets();
    final lock = deviceLock ?? FakeDeviceLock();
    final services = await AppServices.start(
      sharer: sharer,
      documents: documents,
      database: database ?? NativeDatabase.memory(),
      deviceLock: device ?? lock,
      secrets: secrets,
      connectivity: FakeConnectivity(),
      localNetwork: localNetwork ?? FakePermission(),
      cacheDirectory:
          cacheDirectory ?? () async => Directory('build/test-cache'),
      modules: modules ?? [movies, series, subtitles, downloads],
      notifications: notifications,
      periodicCheck: periodicCheck,
    );
    return TestApp._(services, sharer, documents, secrets, lock);
  }

  Future<String> get activeProfile async =>
      (await services.preferences.read()).activeProfileId!;

  Future<String> addProfile(String name) async =>
      ((await services.profiles.createProfile(
        name,
      )) as Ok<Profile, RuleViolation>).value.id;

  /// Saves an instance already probed, in the active profile unless told.
  Future<String> add(
    FakeModule module,
    String name, {
    String? profileId,
    bool enabled = true,
  }) async {
    final added = await services.profiles.addInstance(
      profileId ?? await activeProfile,
      InstanceDraft(
        name: name,
        serviceType: module.id,
        url: Uri.parse('http://server.invalid/$name'),
        authKind: AuthKind.apiKey,
        enabled: enabled,
        probe: module.snapshot,
      ),
      credential: const Credential(apiKey: 'zq-key-0123456789'),
    );
    await services.registry.refresh();
    return (added as Ok<Instance, RuleViolation>).value.id;
  }

  /// The app's root widget.
  Widget get widget => ArrClientApp(services: services);

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(widget);
    await tester.pumpAndSettle();
  }

  /// Takes the app down and stops its services.
  Future<void> stop(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    var closed = false;
    unawaited(services.close().then((_) => closed = true));
    await settle(tester, until: () => closed);
    expect(closed, isTrue, reason: 'the services did not close');
  }
}

/// Runs both the test's clock, on which the database closes its queries, and
/// the real one: cancelling some streams completes only there.
Future<void> settle(WidgetTester tester, {bool Function()? until}) async {
  for (var i = 0; i < 20 && !(until?.call() ?? false); i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(milliseconds: 10));
  }
}
