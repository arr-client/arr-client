library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:arr_client/app/app.dart';
import 'package:arr_client/app/background/device_notifications.dart';
import 'package:arr_client/app/background/periodic_check.dart';
import 'package:arr_client/app/composition.dart';
import 'package:arr_client/app/lock/device_lock.dart';
import 'package:arr_client/app/platform/home_widget.dart';
import 'package:arr_client/app/platform/incoming_share.dart';
import 'package:arr_client/app/platform/launcher_shortcuts.dart';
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

  Completer<void>? deleting;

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

class FakeSharer implements TextSharer {
  final shared = <String>[];

  Exception? failure;

  @override
  Future<void> share(String text) async {
    if (failure case final failure?) throw failure;
    shared.add(text);
  }
}

class FakeIncoming implements IncomingShares {
  String? launched;

  void Function(String text)? _onArrival;

  var closed = 0;

  var listening = false;

  void arrive(String text) => _onArrival!(text);

  @override
  Future<String?> launchedWith() async => launched;

  @override
  void listen(void Function(String text) onArrival) {
    listening = true;
    _onArrival = onArrival;
  }

  @override
  void close() {
    closed++;
    listening = false;
    _onArrival = null;
  }
}

class FakeShortcuts implements LauncherShortcuts {
  FakeShortcuts([this.first]);

  LauncherShortcut? first;

  final _opened = StreamController<LauncherShortcut>.broadcast();

  var closed = false;

  bool get hasListener => _opened.hasListener;

  void open(LauncherShortcut shortcut) => _opened.add(shortcut);

  @override
  Future<LauncherShortcut?> initial() async => first;

  @override
  Stream<LauncherShortcut> get opened => _opened.stream;

  @override
  void close() => closed = true;
}

class FakeDeviceLock implements DeviceLock {
  final asked = <LockPrompt>[];

  LockAnswer? next;

  Completer<LockAnswer>? _asking;

  Duration? away = Duration.zero;

  var protected = true;

  var uncovered = 0;
  var left = 0;
  var restarted = 0;

  var apiLevel = 36;

  void answer(LockAnswer answer) => _asking!.complete(answer);

  @override
  Future<bool> isSupported() async => apiLevel >= minimumLockSdk;

  @override
  Future<LockAnswer> authenticate(LockPrompt prompt) {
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
  Future<void> restart() async => restarted++;

  @override
  Future<void> leave() async => left++;
}

class FakeDocuments implements SetupDocuments {
  final saved = <String, Uint8List>{};

  Uint8List? chosen;

  var accepts = true;

  Exception? failure;

  Completer<void>? saving;

  @override
  Future<bool> save(String name, Uint8List bytes) async {
    await saving?.future;
    if (failure case final failure?) throw failure;
    if (accepts) saved[name] = bytes;
    return accepts;
  }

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
    bool failedOnly = false,
  }) async => const Ok(ResultPage(items: [], page: 1, hasMore: false));

  @override
  ModuleRoute requestsRoute({
    RequestStateFilter? state,
    RequestScope? scope,
    int? counted,
  }) => ModuleRoute(instanceId: instanceId, path: '$module/items/requests');

  @override
  ModuleRoute issuesRoute({bool openOnly = false}) =>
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

  final LibraryProvider Function(InstanceContext context)? library;

  ServiceFailure? failure;

  var newerThanTested = false;

  Completer<void>? gate;

  var probes = 0;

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
    Future<bool> Function()? openLocalNetworkSettings,
    Future<Directory> Function()? cacheDirectory,
    DeviceNotifications notifications = const NoNotifications(),
    PeriodicCheck periodicCheck = const NoPeriodicCheck(),
    LauncherShortcuts shortcuts = const NoLauncherShortcuts(),
    HomeWidget homeWidget = const NoHomeWidget(),
    FakeDeviceLock? deviceLock,
    DeviceLock? device,
    IncomingShares? incoming,
    QueryExecutor? database,
    AppThemeMode? themeMode = AppThemeMode.system,
  }) async {
    final sharer = FakeSharer();
    final documents = FakeDocuments();
    final secrets = MemorySecrets();
    final lock = deviceLock ?? FakeDeviceLock();
    final services = await AppServices.start(
      sharer: sharer,
      incoming: incoming ?? const NoIncomingShares(),
      documents: documents,
      database: database ?? NativeDatabase.memory(),
      deviceLock: device ?? lock,
      secrets: secrets,
      connectivity: FakeConnectivity(),
      localNetwork: localNetwork ?? FakePermission(),
      openLocalNetworkSettings: openLocalNetworkSettings,
      cacheDirectory:
          cacheDirectory ?? () async => Directory('build/test-cache'),
      modules: modules ?? [movies, series, subtitles, downloads],
      notifications: notifications,
      periodicCheck: periodicCheck,
      shortcuts: shortcuts,
      homeWidget: homeWidget,
    );
    if (themeMode != null) await services.preferences.setThemeMode(themeMode);
    return TestApp._(services, sharer, documents, secrets, lock);
  }

  Future<String> get activeProfile async =>
      (await services.preferences.read()).activeProfileId!;

  Future<String> addProfile(String name) async =>
      ((await services.profiles.createProfile(
        name,
      )) as Ok<Profile, RuleViolation>).value.id;

  Future<String> add(
    FakeModule module,
    String name, {
    String? profileId,
    bool enabled = true,
    AuthKind authKind = AuthKind.apiKey,
    Credential credential = const Credential(apiKey: 'zq-key-0123456789'),
  }) async {
    final added = await services.profiles.addInstance(
      profileId ?? await activeProfile,
      InstanceDraft(
        name: name,
        serviceType: module.id,
        url: Uri.parse('http://server.invalid/$name'),
        authKind: authKind,
        enabled: enabled,
        probe: module.snapshot,
      ),
      credential: credential,
    );
    await services.registry.refresh();
    return (added as Ok<Instance, RuleViolation>).value.id;
  }

  Widget get widget => ArrClientApp(services: services);

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(widget);
    await tester.pumpAndSettle();
  }

  Future<void> stop(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    var closed = false;
    unawaited(services.close().then((_) => closed = true));
    await settle(tester, until: () => closed);
    expect(closed, isTrue, reason: 'the services did not close');
  }
}

Future<void> settle(WidgetTester tester, {bool Function()? until}) async {
  for (var i = 0; i < 20 && !(until?.call() ?? false); i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(milliseconds: 10));
  }
}
