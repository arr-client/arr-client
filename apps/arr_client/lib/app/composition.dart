/// The composition root: everything the app runs on is made here, once.
library;

import 'dart:async';
import 'dart:io';

import 'package:core/core.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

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
import 'platform/local_network.dart';
import 'platform/secret_store.dart';
import 'platform/text_sharer.dart';

/// Starts the app's services on the device's own. The integration tests keep
/// their data apart from what the installed app has stored, and stand in for a
/// permission that their emulator does not enforce.
///
/// [inBackground] is for the isolate of a background check, which has no
/// screen: its services only reach the active profile's instances.
Future<AppServices> startOnDevice({
  Future<Directory> Function() dataDirectory = getApplicationSupportDirectory,
  Future<Directory> Function() cacheDirectory = getApplicationCacheDirectory,
  SecretStore secrets = const KeystoreSecretStore(),
  LocalNetworkPermission? localNetwork,
  bool inBackground = false,
}) async {
  final directory = await dataDirectory();
  return AppServices.start(
    // No part of the app's data is backed up (res/xml).
    database: NativeDatabase.createInBackground(
      File('${directory.path}/arr_client.sqlite'),
      setup: (database) {
        prepareConnection(database);
        // SQLite finds no directory for temporary files on Android.
        database.execute('PRAGMA temp_store = MEMORY');
      },
    ),
    secrets: secrets,
    connectivity: DeviceNetworkConnectivity(),
    localNetwork: localNetwork ?? DeviceLocalNetworkPermission(),
    cacheDirectory: cacheDirectory,
    notifications: LocalNotifications(),
    periodicCheck: WorkmanagerCheck(),
    // The isolate of a background check has no window.
    deviceLock: inBackground ? const NoDeviceLock() : const SystemDeviceLock(),
    inBackground: inBackground,
  );
}

/// The services of a running app.
final class AppServices {
  AppServices._({
    required this.database,
    required this.log,
    required this.modules,
    required this.preferences,
    required this.profiles,
    required this.cache,
    required SecretStore secrets,
    required NetworkConnectivity connectivity,
    required this.localNetwork,
    required this.sharer,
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

  /// Makes the services, creates the first profile if there is none, loads the
  /// active one and begins probing its instances. If that fails, what was
  /// opened is closed again and the error is thrown.
  ///
  /// [inBackground] only loads the active profile: nothing is created, probed
  /// or scheduled.
  static Future<AppServices> start({
    required QueryExecutor database,
    required SecretStore secrets,
    required NetworkConnectivity connectivity,
    required LocalNetworkPermission localNetwork,
    required Future<Directory> Function() cacheDirectory,
    Iterable<ServiceModule>? modules,
    TextSharer sharer = const SystemTextSharer(),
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
      secrets: secrets,
      connectivity: connectivity,
      localNetwork: localNetwork,
      sharer: sharer,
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

  /// The database under the repositories.
  final AppDatabase database;

  /// The diagnostic log.
  final DiagnosticLog log;

  /// The registered modules.
  final ModuleRegistry modules;

  /// The operating system's local network permission.
  final LocalNetworkPermission localNetwork;

  /// The system's share sheet.
  final TextSharer sharer;

  /// The system's document screens, for setup files, behind app lock.
  late final SetupDocuments documents;

  /// App lock.
  late final AppLockController lock;

  /// The user's preferences.
  final PreferencesRepository preferences;

  /// Profiles and their instances.
  final ProfileRepository profiles;

  /// What was last read from the servers.
  final CacheRepository cache;

  /// The shared flows module screens ask for.
  final navigator = RouterAppNavigator();

  /// The artwork of every instance.
  late final ArtworkCache artwork;

  /// The active profile's instances.
  late final InstanceRegistry registry;

  /// Probes them without being asked.
  late final InstanceProber prober;

  /// Notifications: permission, subscriptions and taps.
  late final NotificationService notifications;

  /// Exports and imports the setup. A test may stand another in for it, to
  /// have it answer what the real one rarely or never does.
  late SetupBackup backup;

  /// The preferences as last read.
  var currentPreferences = const Preferences();

  StreamSubscription<Preferences>? _watch;

  Future<void> _start() async {
    await profiles.ensureDefaultProfile();
    currentPreferences = await preferences.read();
    // App lock is offered from Android 11. Where it is not, it is never on,
    // whatever was saved (by a build before, say), and what was saved goes.
    final supported = await lock.checkSupported();
    if (!supported && currentPreferences.appLock != const AppLock()) {
      await preferences.setAppLock(const AppLock());
      currentPreferences = await preferences.read();
    }
    // Locked, if so set, before there is anything to show.
    lock.start(currentPreferences.appLock, supported: supported);
    _watch = preferences.watch().listen(
      (value) {
        currentPreferences = value;
        lock.configure(value.appLock);
      },
      onError: (Object error) =>
          _warn('The preferences could not be read', error),
    );
    // Before the registry starts, so that it sees the first scope.
    prober.start();
    await registry.start();
    notifications.start();
  }

  /// Catches up with what was saved while the app was in the background, and
  /// checks once more what could not be used when last checked, as it may be
  /// back.
  Future<void> resume() async {
    try {
      await registry.refresh();
    } catch (error) {
      _warn('The profiles could not be read', error);
    }
    for (final active in registry.scope?.instances ?? <ActiveInstance>[]) {
      // Nothing is sent for a latched one.
      if (active.connection is ConnectionOffline) {
        prober.probe(active.instance.id);
      }
    }
  }

  /// Stops everything. Writes under way still finish.
  Future<void> close() async {
    await notifications.close();
    await prober.close();
    await registry.close();
    await _watch?.cancel();
    await artwork.close();
    await database.close();
    lock.dispose();
  }

  // The type only: the text of an error may quote an address or a secret.
  void _warn(String message, Object error) =>
      log.log(LogLevel.warning, '$message (${error.runtimeType})');
}
