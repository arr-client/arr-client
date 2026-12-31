library;

import 'dart:async';
import 'dart:io';

import 'package:core/core.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:platform_local_network/platform_local_network.dart';

import '../features/settings/backup/setup_documents.dart';
import 'background/device_notifications.dart';
import 'background/notification_service.dart';
import 'background/periodic_check.dart';
import 'lock/app_lock_controller.dart';
import 'lock/device_lock.dart';
import 'lock/locked_documents.dart';
import 'modules.dart';
import 'navigation/router_app_navigator.dart';
import 'platform/connectivity.dart';
import 'platform/file_chooser.dart';
import 'platform/home_widget.dart';
import 'platform/incoming_share.dart';
import 'platform/launcher_shortcuts.dart';
import 'platform/local_network.dart';
import 'platform/secret_store.dart';
import 'platform/text_sharer.dart';

Future<AppServices> startOnDevice({
  Future<Directory> Function() dataDirectory = getApplicationSupportDirectory,
  Future<Directory> Function() cacheDirectory = getApplicationCacheDirectory,
  SecretStore secrets = const KeystoreSecretStore(),
  LocalNetworkPermission? localNetwork,
  Future<bool> Function()? openLocalNetworkSettings,
  bool inBackground = false,
}) async {
  final directory = await dataDirectory();
  return AppServices.start(
    database: NativeDatabase.createInBackground(
      File('${directory.path}/arr_client.sqlite'),
      setup: (database) {
        prepareConnection(database);
        database.execute('PRAGMA temp_store = MEMORY');
      },
    ),
    secrets: secrets,
    connectivity: DeviceNetworkConnectivity(),
    localNetwork: localNetwork ?? DeviceLocalNetworkPermission(),
    openLocalNetworkSettings:
        openLocalNetworkSettings ?? const LocalNetworkPlatform().openSettings,
    cacheDirectory: cacheDirectory,
    notifications: LocalNotifications(),
    periodicCheck: WorkmanagerCheck(),
    deviceLock: inBackground ? const NoDeviceLock() : const SystemDeviceLock(),
    incoming: inBackground ? const NoIncomingShares() : SystemIncomingShares(),
    shortcuts: inBackground
        ? const NoLauncherShortcuts()
        : SystemLauncherShortcuts(),
    homeWidget: inBackground ? const NoHomeWidget() : SystemHomeWidget(),
    inBackground: inBackground,
  );
}

final class AppServices {
  AppServices._({
    required this.database,
    required this.log,
    required this.modules,
    required this.preferences,
    required this.profiles,
    required this.cache,
    required this.seen,
    required SecretStore secrets,
    required this.connectivity,
    required this.localNetwork,
    required this.openLocalNetworkSettings,
    required this.sharer,
    required this.incoming,
    required this.shortcuts,
    required this.homeWidget,
    required SetupDocuments documents,
    required DeviceLock deviceLock,
    required Future<Directory> Function() cacheDirectory,
    required DeviceNotifications notifications,
    required PeriodicCheck periodicCheck,
  }) {
    lock = AppLockController(deviceLock, log);
    this.documents = LockedDocuments(documents, lock);
    artwork = ArtworkCache(
      directory: cacheDirectory,
      loadRemote: () => currentPreferences.loadThirdPartyArtwork,
    );
    registry = InstanceRegistry(
      modules: modules,
      profiles: profiles,
      preferences: preferences,
      cache: cache,
      artwork: artwork,
      navigator: navigator,
      log: log,
      localNetwork: localNetwork,
      seen: seen,
      files: const AppFileChooser(),
    );
    backup = SetupBackup(
      database: database,
      profiles: profiles,
      preferences: preferences,
      secrets: secrets,
      log: log,
      modules: modules.modules,
    );
    prober = InstanceProber(
      registry: registry,
      modules: modules,
      profiles: profiles,
      connectivity: connectivity,
      log: log,
    );
    this.notifications = NotificationService(
      device: notifications,
      periodic: periodicCheck,
      engine: NotificationEngine(database: database, log: log),
      registry: registry,
      log: log,
    );
  }

  static Future<AppServices> start({
    required QueryExecutor database,
    required SecretStore secrets,
    required NetworkConnectivity connectivity,
    required LocalNetworkPermission localNetwork,
    Future<bool> Function()? openLocalNetworkSettings,
    required Future<Directory> Function() cacheDirectory,
    Iterable<ServiceModule>? modules,
    TextSharer sharer = const SystemTextSharer(),
    IncomingShares incoming = const NoIncomingShares(),
    LauncherShortcuts shortcuts = const NoLauncherShortcuts(),
    HomeWidget homeWidget = const NoHomeWidget(),
    DeviceNotifications notifications = const NoNotifications(),
    PeriodicCheck periodicCheck = const NoPeriodicCheck(),
    bool inBackground = false,
    SetupDocuments documents = const SystemSetupDocuments(),
    DeviceLock deviceLock = const NoDeviceLock(),
  }) async {
    final log = DiagnosticLog();
    final registered = ModuleRegistry(modules ?? serviceModules());
    final store = AppDatabase(database);
    final preferences = PreferencesRepository(store);
    final services = AppServices._(
      database: store,
      log: log,
      modules: registered,
      preferences: preferences,
      profiles: ProfileRepository(
        database: store,
        secrets: secrets,
        log: log,
        preferences: preferences,
        modules: registered.modules,
      ),
      cache: CacheRepository(store),
      seen: SeenRepository(store),
      secrets: secrets,
      connectivity: connectivity,
      localNetwork: localNetwork,
      openLocalNetworkSettings:
          openLocalNetworkSettings ?? const LocalNetworkPlatform().openSettings,
      sharer: sharer,
      incoming: incoming,
      shortcuts: shortcuts,
      homeWidget: homeWidget,
      documents: documents,
      deviceLock: deviceLock,
      cacheDirectory: cacheDirectory,
      notifications: notifications,
      periodicCheck: periodicCheck,
    );
    try {
      await (inBackground ? services.registry.start() : services._start());
      return services;
    } catch (_) {
      await services.close();
      rethrow;
    }
  }

  final AppDatabase database;

  final DiagnosticLog log;

  final ModuleRegistry modules;

  final LocalNetworkPermission localNetwork;
  final Future<bool> Function() openLocalNetworkSettings;
  final NetworkConnectivity connectivity;

  final TextSharer sharer;

  final IncomingShares incoming;

  final LauncherShortcuts shortcuts;

  final HomeWidget homeWidget;

  late final SetupDocuments documents;

  late final AppLockController lock;

  final PreferencesRepository preferences;

  final ProfileRepository profiles;

  final CacheRepository cache;

  final SeenRepository seen;

  final navigator = RouterAppNavigator();

  late final ArtworkCache artwork;

  late final InstanceRegistry registry;

  late final InstanceProber prober;

  late final NotificationService notifications;

  late SetupBackup backup;

  var currentPreferences = const Preferences();

  StreamSubscription<Preferences>? _watch;

  Future<void> _start() async {
    await profiles.ensureDefaultProfile();
    currentPreferences = await preferences.read();
    final supported = await lock.checkSupported();
    if (!supported && currentPreferences.appLock != const AppLock()) {
      await preferences.setAppLock(const AppLock());
      currentPreferences = await preferences.read();
    }
    lock.start(currentPreferences.appLock, supported: supported);
    _watch = preferences.watch().listen(
      (value) {
        currentPreferences = value;
        lock.configure(value.appLock);
        if (lock.enabled) unawaited(homeWidget.clear());
      },
      onError: (Object error) =>
          _warn('The preferences could not be read', error),
    );
    prober.start();
    await registry.start();
    notifications.start();
  }

  Future<void> resume() async {
    try {
      await registry.refresh();
    } catch (error) {
      _warn('The profiles could not be read', error);
    }
    for (final active in registry.scope?.instances ?? <ActiveInstance>[]) {
      if (active.connection is ConnectionOffline) {
        prober.probe(active.instance.id);
      }
    }
  }

  Future<void> close() async {
    shortcuts.close();
    homeWidget.close();
    await notifications.close();
    await prober.close();
    await registry.close();
    await _watch?.cancel();
    await artwork.close();
    await database.close();
    lock.dispose();
  }

  void _warn(String message, Object error) =>
      log.log(LogLevel.warning, '$message (${error.runtimeType})');
}
