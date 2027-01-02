import 'dart:async';
import 'dart:convert';

import '../artwork/artwork_cache.dart';
import '../cache/cache_repository.dart';
import '../instances/auth_kind.dart';
import '../instances/instance.dart';
import '../instances/probe_snapshot_json.dart';
import '../instances/profile_repository.dart';
import '../logging/diagnostic_log.dart';
import '../logging/log_level.dart';
import '../module/app_navigator.dart';
import '../module/instance_context.dart';
import '../module/service_module.dart';
import '../platform/file_chooser.dart';
import '../platform/local_network_permission.dart';
import '../preferences/preferences_repository.dart';
import '../seen/seen_repository.dart';
import '../session/instance_session.dart';
import 'active_instance.dart';
import 'instance_connection.dart';
import 'instance_lease.dart';
import 'module_registry.dart';
import 'profile_scope.dart';

final class InstanceRegistry {
  InstanceRegistry({
    required this._modules,
    required this._profiles,
    required this._preferences,
    required this._cache,
    required this._artwork,
    required this._navigator,
    required this._log,
    required this._localNetwork,
    this._seen,
    this._files,
    this._timeout = const Duration(seconds: 30),
  });

  final ModuleRegistry _modules;
  final ProfileRepository _profiles;
  final PreferencesRepository _preferences;
  final CacheRepository _cache;
  final SeenRepository? _seen;
  final FileChooser? _files;
  final ArtworkCache _artwork;
  final AppNavigator _navigator;
  final DiagnosticLog _log;
  final LocalNetworkPermission _localNetwork;
  final Duration _timeout;

  final _scopes = StreamController<ProfileScope?>.broadcast();
  StreamSubscription<void>? _watch;

  final _links = <String, SessionLink>{};

  final _signIns = SharedSignIns();

  var _entries = <String, _Entry>{};

  _Activation? _activation;
  ProfileScope? _scope;

  var _addresses = <String, String>{};

  Future<void> _pending = Future.value();
  var _switching = 0;
  var _closed = false;

  ProfileScope? get scope => _scope;

  Stream<ProfileScope?> get changes => _scopes.stream;

  Future<void> start() {
    if (_watch != null) throw StateError('Already started');
    _watch = _profiles.changes.listen(
      (_) => unawaited(
        refresh().catchError((Object error) {
          _warn('The profiles could not be read', error);
        }),
      ),
    );
    return refresh();
  }

  Future<void> refresh() => _enqueue(_reload);

  Future<void> switchTo(String profileId) {
    _switching++;
    if (_activation != null && _activation?.profileId != profileId) {
      _deactivate();
      _publish(null);
    }
    return _enqueue(() async {
      try {
        await _preferences.setActiveProfile(profileId);
      } finally {
        _switching--;
        await _reload();
      }
    });
  }

  void setConnection(ActiveInstance instance, InstanceConnection connection) {
    if (!instance.isCurrent) return;
    final entry = _entries[instance.instance.id];
    if (entry == null) return;
    entry.active = entry.active.withConnection(connection);
    _publishEntries();
  }

  void resetConnections() {
    if (_entries.isEmpty) return;
    for (final entry in _entries.values) {
      entry.active = entry.active.withConnection(const ConnectionUnknown());
    }
    _publishEntries();
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _deactivate();
    _scope = null;
    await _watch?.cancel();
    await _pending;
    await _scopes.close();
  }

  Future<void> _enqueue(Future<void> Function() job) {
    final done = _pending.then((_) => job());
    _pending = done.then((_) {}, onError: (Object _) {});
    return done;
  }

  Future<void> _reload() async {
    if (_closed) return;
    final activeId = (await _preferences.read()).activeProfileId;
    final instances = <Instance>[];
    final unreadable = <String>[];
    for (final profile in await _profiles.profiles()) {
      final saved = await _profiles.savedInstances(profile.id);
      instances.addAll(saved.instances);
      unreadable.addAll([for (final one in saved.unreadable) one.id]);
    }
    if (_closed || _switching > 0) return;
    _apply(activeId, instances);
    _clearArtwork(instances, unreadable);
  }

  void _apply(String? profileId, List<Instance> instances) {
    final versions = {for (final saved in instances) saved.id: _version(saved)};
    var changed = false;
    if (_activation?.profileId != profileId) {
      _deactivate(versions);
      if (profileId != null) _activation = _Activation(profileId);
      changed = true;
    }
    if (profileId == null) {
      if (changed) _publish(null);
      return;
    }

    final wanted = [
      for (final saved in instances)
        if (saved.profileId == profileId &&
            saved.enabled &&
            _modules[saved.serviceType] != null)
          saved,
    ];
    final kept = <String, _Entry>{};
    for (final saved in wanted) {
      final old = _entries[saved.id];
      if (old != null && old.lease.link.version == versions[saved.id]) {
        kept[saved.id] = old;
      }
    }
    for (final MapEntry(key: id, value: entry) in _entries.entries) {
      if (kept.containsKey(id)) continue;
      entry.lease.retire(outdated: versions[id] != entry.lease.link.version);
      changed = true;
    }

    final entries = <String, _Entry>{};
    for (final saved in wanted) {
      final record = _record(saved);
      var entry = kept[saved.id];
      if (entry == null) {
        final module = _modules[saved.serviceType]!;
        final lease = InstanceLease(_link(saved, module));
        entry = _Entry(record, lease, _activate(saved, module, lease));
        changed = true;
      } else if (entry.record != record) {
        entry = _Entry(
          record,
          entry.lease,
          _activate(
            saved,
            entry.active.module,
            entry.lease,
          ).withConnection(entry.active.connection),
        );
        changed = true;
      }
      entries[saved.id] = entry;
    }
    final reordered = entries.keys.join() != _entries.keys.join();
    _entries = entries;
    if (changed || reordered) _publishEntries();
  }

  SessionLink _link(Instance instance, ServiceModule module) {
    final version = _version(instance);
    final open = _links[instance.id];
    if (open != null && open.version == version) return open..take();
    return _links[instance.id] = SessionLink(
      InstanceSession(
        profiles: _profiles,
        instanceId: instance.id,
        handler: module.sessionHandler,
        apiKeyHeader: module.descriptor.apiKeyHeader,
        log: _log,
        localNetwork: _localNetwork,
        timeout: _timeout,
        signIns: _signIns,
      ),
      version: version,
      signsIn: _signsIn(instance, module),
      onClosed: (closed) {
        if (identical(_links[instance.id], closed)) _links.remove(instance.id);
      },
    );
  }

  ActiveInstance _activate(
    Instance instance,
    ServiceModule module,
    InstanceLease lease,
  ) => ActiveInstance(
    module: module,
    isCurrent: () => lease.isCurrent,
    context: InstanceContext(
      instance: instance,
      http: lease,
      artwork: _artwork.loaderFor(instance.id, lease),
      navigator: _navigator,
      cache: LeasedCache(_cache.scope(instance.id), lease),
      seen: _seen?.scope(instance.id),
      episodeColumns: switch (_activation?.profileId) {
        final profileId? => _preferences.episodeColumnsScope(profileId),
        null => null,
      },
      discoverLayout: switch (_activation?.profileId) {
        final profileId? => _preferences.discoverLayoutScope(profileId),
        null => null,
      },
      albumsLayout: switch (_activation?.profileId) {
        final profileId? => _preferences.albumsLayoutScope(profileId),
        null => null,
      },
      booksLayout: switch (_activation?.profileId) {
        final profileId? => _preferences.booksLayoutScope(profileId),
        null => null,
      },
      savedTitles: switch (_activation?.profileId) {
        final profileId? => _preferences.savedTitlesScope(profileId),
        null => null,
      },
      followedPeople: switch (_activation?.profileId) {
        final profileId? => _preferences.followedPeopleScope(profileId),
        null => null,
      },
      watchRegion: switch (_activation?.profileId) {
        final profileId? => _preferences.watchRegionScope(profileId),
        null => null,
      },
      logger: _log,
      files: _files,
      session: _signsIn(instance, module) ? lease : null,
    ),
  );

  static bool _signsIn(Instance instance, ServiceModule module) =>
      module.sessionHandler != null &&
      switch (instance.authKind) {
        AuthKind.userPassword ||
        AuthKind.mediaServerAccount ||
        AuthKind.quickConnect => true,
        AuthKind.apiKey || AuthKind.none => false,
      };

  void _deactivate([Map<String, String>? versions]) {
    _activation?.ended = true;
    _activation = null;
    for (final MapEntry(key: id, value: entry) in _entries.entries) {
      entry.lease.retire(
        outdated: versions != null && versions[id] != entry.lease.link.version,
      );
    }
    _entries = {};
  }

  void _publishEntries() {
    final activation = _activation;
    if (activation == null) return;
    _publish(
      ProfileScope(
        profileId: activation.profileId,
        instances: List.unmodifiable([
          for (final entry in _entries.values) entry.active,
        ]),
        isCurrent: () => !activation.ended,
        log: _log,
      ),
    );
  }

  void _publish(ProfileScope? scope) {
    _scope = scope;
    if (!_scopes.isClosed) _scopes.add(scope);
  }

  void _clearArtwork(List<Instance> instances, List<String> unreadable) {
    final addresses = {
      for (final instance in instances) instance.id: instance.url.toString(),
      for (final id in unreadable) id: '',
    };
    for (final MapEntry(key: id, value: address) in _addresses.entries) {
      if (addresses[id] == address) continue;
      unawaited(
        _artwork.clear(instanceId: id).catchError((Object error) {
          _warn('Artwork could not be cleared', error);
        }),
      );
    }
    _addresses = addresses;
  }

  void _warn(String message, Object error) =>
      _log.log(LogLevel.warning, '$message (${error.runtimeType})');

  static String _version(Instance instance) => jsonEncode([
    instance.updatedAt.toIso8601String(),
    instance.url.toString(),
    instance.authKind.name,
    instance.certPin,
    instance.customCa,
  ]);

  static String _record(Instance instance) => jsonEncode([
    _version(instance),
    instance.name,
    instance.sortOrder,
    instance.authFailed,
    instance.detectedVersion,
    instance.unsupportedVersion,
    if (instance.lastProbe case final probe?) encodeProbeSnapshot(probe),
    for (final link in instance.links) [link.type.name, link.instanceId],
  ]);
}

final class _Activation {
  _Activation(this.profileId);

  final String profileId;
  var ended = false;
}

final class _Entry {
  _Entry(this.record, this.lease, this.active);

  final String record;
  final InstanceLease lease;

  ActiveInstance active;
}
