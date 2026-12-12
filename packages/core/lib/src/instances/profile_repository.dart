import 'package:drift/drift.dart';

import '../logging/diagnostic_log.dart';
import '../logging/log_level.dart';
import '../module/module_category.dart';
import '../module/module_descriptor.dart';
import '../module/result.dart';
import '../module/service_module.dart';
import '../preferences/preferences_repository.dart';
import '../secrets/secret_store.dart';
import '../storage/database.dart';
import 'auth_kind.dart';
import 'credential.dart';
import 'credential_json.dart';
import 'instance.dart';
import 'instance_draft.dart';
import 'instance_link.dart';
import 'instance_rules.dart';
import 'probe_snapshot.dart';
import 'probe_snapshot_json.dart';
import 'profile.dart';
import 'rule_violation.dart';
import 'secret_changes.dart';
import 'uuid.dart';

typedef InstanceAccess = ({Instance instance, Credential? credential});

typedef UnreadableInstance = ({String id, String name, String serviceType});

typedef SavedInstances = ({
  List<Instance> instances,
  List<UnreadableInstance> unreadable,
});

typedef _Sibling = ({
  String id,
  String name,
  String serviceType,
  int sortOrder,
});

class ProfileRepository {
  ProfileRepository({
    required this._database,
    required this._secrets,
    required this._log,
    required this._preferences,
    required Iterable<ServiceModule> modules,
    this._now = DateTime.now,
  }) : _modules = {for (final module in modules) module.id: module.descriptor};

  static const _defaultName = 'Default';

  final AppDatabase _database;
  final SecretStore _secrets;
  final DiagnosticLog _log;
  final PreferencesRepository _preferences;
  final Map<String, ModuleDescriptor> _modules;
  final DateTime Function() _now;

  Future<void> ensureDefaultProfile() async {
    await _database.transaction(() async {
      final existing = await profiles();
      final first = existing.isEmpty
          ? await _insertProfile(_defaultName, existing)
          : existing.first;
      if ((await _preferences.read()).activeProfileId == null) {
        await _preferences.setActiveProfile(first.id);
      }
    });
    final pending = await _database
        .select(_database.pendingSecretDeletions)
        .get();
    await _erase([for (final row in pending) row.secretKey]);
  }

  Stream<void> get changes => _database
      .tableUpdates(
        TableUpdateQuery.onAllTables([
          _database.profiles,
          _database.instances,
          _database.instanceLinks,
          _database.appPreferences,
        ]),
      )
      .map((_) {});

  Future<List<Profile>> profiles() async {
    final query = _database.select(_database.profiles)
      ..orderBy([
        (row) => OrderingTerm(expression: row.sortOrder),
        (row) => OrderingTerm(expression: row.id),
      ]);
    return [
      for (final row in await query.get())
        Profile(id: row.id, name: row.name, sortOrder: row.sortOrder),
    ];
  }

  Future<Result<Profile, RuleViolation>> createProfile(String name) =>
      _database.transaction(() async {
        final existing = await profiles();
        final violation = _checkProfileName(name, existing);
        if (violation != null) return Err(violation);
        return Ok(await _insertProfile(name, existing));
      });

  Future<Result<void, RuleViolation>> renameProfile(String id, String name) =>
      _database.transaction(() async {
        final existing = await profiles();
        _require(existing.any((profile) => profile.id == id), id);
        final violation = _checkProfileName(name, existing, except: id);
        if (violation != null) return Err(violation);
        await (_database.update(_database.profiles)
              ..where((row) => row.id.equals(id)))
            .write(ProfilesCompanion(name: Value(name)));
        return const Ok(null);
      });

  Future<Result<Profile, RuleViolation>> copyProfile(
    String id, {
    required String name,
  }) => _changing((secrets) async {
    final existing = await profiles();
    _require(existing.any((profile) => profile.id == id), id);
    final violation = _checkProfileName(name, existing);
    if (violation != null) return Err(violation);

    final copy = await _insertProfile(name, existing);
    final originals = [
      for (final instance in await instances(id))
        (await _instanceRow(instance.id))!,
    ];
    final ids = {for (final row in originals) row.id: newUuid()};
    final now = _now().toUtc();

    for (final row in originals) {
      await _database
          .into(_database.instances)
          .insert(
            row.copyWith(
              id: ids[row.id],
              profileId: copy.id,
              createdAt: now,
              updatedAt: now,
            ),
          );
    }
    for (final MapEntry(key: from, value: to) in ids.entries) {
      for (final link in await _linkRows([from])) {
        if (!ids.containsKey(link.targetInstanceId)) continue;
        await _database
            .into(_database.instanceLinks)
            .insert(
              link.copyWith(
                instanceId: to,
                targetInstanceId: ids[link.targetInstanceId],
              ),
            );
      }
      final subscriptions = await (_database.select(
        _database.notificationSubscriptions,
      )..where((row) => row.instanceId.equals(from))).get();
      for (final subscription in subscriptions) {
        await _database
            .into(_database.notificationSubscriptions)
            .insert(subscription.copyWith(instanceId: to));
      }
    }
    await _preferences.copyViews(
      fromProfileId: id,
      toProfileId: copy.id,
      instanceIds: ids,
    );
    for (final MapEntry(key: from, value: to) in ids.entries) {
      final stored = await credential(from);
      if (stored != null) {
        await secrets.write(_key(to), encodeCredential(stored), previous: null);
      }
    }
    return Ok(copy);
  });

  Future<Result<void, RuleViolation>> deleteProfile(String id) async {
    final keys = <String>[];
    final result = await _database.transaction<Result<void, RuleViolation>>(
      () async {
        final existing = await profiles();
        if (!existing.any((profile) => profile.id == id)) return const Ok(null);
        if (existing.length == 1) return const Err(RuleViolation.lastProfile);

        final active = (await _preferences.read()).activeProfileId;
        keys.addAll([for (final other in await _siblings(id)) _key(other.id)]);
        await _addPending(keys);
        await (_database.delete(
          _database.profiles,
        )..where((row) => row.id.equals(id))).go();
        if (active == id || active == null) {
          await _preferences.setActiveProfile(
            existing.firstWhere((profile) => profile.id != id).id,
          );
        }
        return const Ok(null);
      },
    );
    await _erase(keys);
    return result;
  }

  Future<List<Instance>> instances(String profileId) async =>
      (await savedInstances(profileId)).instances;

  Future<SavedInstances> savedInstances(String profileId) =>
      _database.transaction(() async {
        final table = _database.instances;
        final query = _database.selectOnly(table)
          ..addColumns([table.id])
          ..where(table.profileId.equals(profileId))
          ..orderBy([
            OrderingTerm(expression: table.sortOrder),
            OrderingTerm(expression: table.id),
          ]);
        final found = <Instance>[];
        final unreadable = <UnreadableInstance>[];
        Map<String, _Sibling>? siblings;
        for (final result in await query.get()) {
          final id = result.read(table.id)!;
          try {
            if (await instance(id) case final read?) found.add(read);
          } catch (error) {
            if (!isDamagedValue(error)) rethrow;
            _leftOut(id, error);
            siblings ??= {
              for (final one in await _siblings(profileId)) one.id: one,
            };
            final (:name, :serviceType, id: _, sortOrder: _) = siblings[id]!;
            unreadable.add((id: id, name: name, serviceType: serviceType));
          }
        }
        return (instances: found, unreadable: unreadable);
      });

  final _unreadable = <String>{};

  void _leftOut(String id, Object error) {
    if (_unreadable.add(id)) _warn('The instance $id could not be read', error);
  }

  Future<Instance?> instance(String id) => _database.transaction(() async {
    final row = await _instanceRow(id);
    return row == null ? null : _instance(row, await _linkRows([id]));
  });

  Future<InstanceAccess?> instanceWithCredential(String id) =>
      _database.transaction(() async {
        final found = await instance(id);
        if (found == null) return null;
        return (instance: found, credential: await credential(id));
      });

  Future<Result<Instance, RuleViolation>> addInstance(
    String profileId,
    InstanceDraft draft, {
    Credential credential = const Credential(),
  }) {
    _log.addCredential(credential);
    return _changing((secrets) async {
      _require(
        (await profiles()).any((profile) => profile.id == profileId),
        profileId,
      );
      final siblings = await _siblings(profileId);
      final violation =
          _checkDraft(draft, siblings) ?? _checkCredential(draft, credential);
      if (violation != null) return Err(violation);

      final id = newUuid();
      final now = _now().toUtc();
      final probe = draft.probe;
      await _database
          .into(_database.instances)
          .insert(
            InstancesCompanion.insert(
              id: id,
              profileId: profileId,
              name: draft.name,
              serviceType: draft.serviceType,
              url: draft.url.toString(),
              authKind: draft.authKind,
              authFailed: Value(draft.authRejected),
              certPin: Value(draft.acceptedCertPin),
              customCa: Value(draft.customCa),
              enabled: Value(draft.enabled),
              sortOrder: Value(_after([for (final s in siblings) s.sortOrder])),
              detectedVersion: Value(probe?.version),
              lastProbe: Value(
                probe == null ? null : encodeProbeSnapshot(probe),
              ),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _insertLinks(id, draft.links);
      final encoded = encodeCredential(credential);
      if (encoded != encodeCredential(const Credential())) {
        await secrets.write(_key(id), encoded, previous: null);
      }
      return Ok((await instance(id))!);
    });
  }

  Future<Result<Instance, RuleViolation>> updateInstance(
    String id,
    InstanceDraft draft, {
    Credential? credential,
  }) {
    if (credential != null) _log.addCredential(credential);
    return _changing((secrets) async {
      final row = await _instanceRow(id);
      if (row == null) throw ArgumentError.value(id, 'id', 'does not exist');
      if (draft.serviceType != row.serviceType) {
        return const Err(RuleViolation.serviceTypeChanged);
      }
      final violation = _checkDraft(
        draft,
        await _siblings(row.profileId),
        id: id,
        kept: await _linkTargets(id),
      );
      if (violation != null) return Err(violation);

      final newOrigin = isOtherOrigin(Uri.parse(row.url), draft.url);
      final newUrl = draft.url.toString() != row.url;
      var credentialEdited = false;
      if (credential == null) {
        final refused = await _keepCredential(row, draft, newOrigin, secrets);
        if (refused != null) return Err(refused);
      } else {
        switch (await _replaceCredential(
          row,
          draft,
          credential,
          newOrigin,
          secrets,
        )) {
          case Ok(:final value):
            credentialEdited = value;
          case Err(:final error):
            return Err(error);
        }
      }

      final probe = draft.probe;
      await (_database.update(
        _database.instances,
      )..where((other) => other.id.equals(id))).write(
        InstancesCompanion(
          name: Value(draft.name),
          url: Value(draft.url.toString()),
          authKind: Value(draft.authKind),
          authFailed: draft.authRejected
              ? const Value(true)
              : credentialEdited
              ? const Value(false)
              : const Value.absent(),
          certPin:
              draft.acceptedCertPin != null || draft.removeCertPin || newOrigin
              ? Value(draft.acceptedCertPin)
              : const Value.absent(),
          customCa: Value(draft.customCa),
          enabled: Value(draft.enabled),
          detectedVersion: probe != null || newUrl
              ? Value(probe?.version)
              : const Value.absent(),
          lastProbe: probe != null
              ? Value(encodeProbeSnapshot(probe))
              : const Value.absent(),
          unsupportedVersion: probe != null || newUrl
              ? const Value(null)
              : const Value.absent(),
          updatedAt: Value(_now().toUtc()),
        ),
      );
      await (_database.delete(
        _database.instanceLinks,
      )..where((link) => link.instanceId.equals(id))).go();
      await _insertLinks(id, draft.links);
      return Ok((await instance(id))!);
    });
  }

  Future<void> reorderInstances(String profileId, List<String> ids) =>
      _database.transaction(() async {
        _require(
          (await profiles()).any((profile) => profile.id == profileId),
          profileId,
        );
        final table = _database.instances;
        final query = _database.selectOnly(table)
          ..addColumns([table.id])
          ..where(table.profileId.equals(profileId))
          ..orderBy([
            OrderingTerm(expression: table.sortOrder),
            OrderingTerm(expression: table.id),
          ]);
        final stored = await query.map((row) => row.read(table.id)!).get();
        final next = {...ids.where(stored.contains), ...stored};
        for (final (order, id) in next.indexed) {
          await (_database.update(table)..where(
                (row) => row.id.equals(id) & row.sortOrder.equals(order).not(),
              ))
              .write(InstancesCompanion(sortOrder: Value(order)));
        }
      });

  Future<void> deleteInstance(String id) async {
    final deleted = await _database.transaction(() async {
      if (!await _exists(id)) return false;
      await _addPending([_key(id)]);
      await _preferences.removeInstanceFromViews(id);
      await (_database.delete(
        _database.instances,
      )..where((row) => row.id.equals(id))).go();
      return true;
    });
    if (deleted) await _erase([_key(id)]);
  }

  Future<Credential?> credential(String instanceId) async {
    final text = await _secrets.read(_key(instanceId));
    if (text == null) return null;
    final credential = decodeCredential(text);
    if (credential != null) _log.addCredential(credential);
    return credential;
  }

  Future<void> markAuthFailed(String instanceId) =>
      _setAuthFailed(instanceId, true);

  Future<void> retryAuth(String instanceId) =>
      _setAuthFailed(instanceId, false);

  Future<void> rejectAuth(InstanceAccess used) =>
      _database.transaction(() async {
        final id = used.instance.id;
        final found = await instance(id);
        if (found == null) return;
        Credential? stored;
        try {
          stored = await credential(id);
        } catch (error) {
          _warn('A rejected credential could not be compared', error);
          stored = used.credential;
        }
        if (_isUnchanged((instance: found, credential: stored), used)) {
          await markAuthFailed(id);
        }
      });

  Future<bool> saveSession(InstanceAccess used, String cookie) {
    _log.addCredential(Credential(sessionCookie: cookie));
    return _changing((secrets) async {
      final current = await instanceWithCredential(used.instance.id);
      if (current == null || !_isUnchanged(current, used)) return false;
      await _writeSession(
        used.instance.id,
        current.credential,
        cookie,
        secrets,
      );
      return true;
    });
  }

  Future<void> dropSession(InstanceAccess used) => _changing((secrets) async {
    final cookie = used.credential?.sessionCookie;
    final id = used.instance.id;
    final stored = (await instanceWithCredential(id))?.credential;
    if (cookie == null || stored?.sessionCookie != cookie) return;
    await _writeSession(id, stored, null, secrets);
  });

  Future<bool> recordProbe(InstanceAccess used, ProbeSnapshot probe) =>
      _recordFinding(
        used,
        InstancesCompanion(
          detectedVersion: Value(probe.version),
          lastProbe: Value(encodeProbeSnapshot(probe)),
          unsupportedVersion: const Value(null),
        ),
      );

  Future<bool> recordUnsupportedVersion(InstanceAccess used, String? version) =>
      _recordFinding(
        used,
        InstancesCompanion(unsupportedVersion: Value(version ?? '')),
      );

  Future<bool> _recordFinding(
    InstanceAccess used,
    InstancesCompanion finding,
  ) => _database.transaction(() async {
    final id = used.instance.id;
    final current = await instanceWithCredential(id);
    if (current == null || !_isUnchanged(current, used)) return false;
    await (_database.update(
      _database.instances,
    )..where((row) => row.id.equals(id))).write(finding);
    return true;
  });

  Future<void> _writeSession(
    String id,
    Credential? stored,
    String? cookie,
    SecretChanges secrets,
  ) => secrets.write(
    _key(id),
    encodeCredential(withSession(stored ?? const Credential(), cookie)),
    previous: stored == null ? null : encodeCredential(stored),
  );

  static bool _isUnchanged(InstanceAccess a, InstanceAccess b) =>
      a.instance.url == b.instance.url &&
      a.instance.authKind == b.instance.authKind &&
      _entered(a.credential) == _entered(b.credential);

  static String _entered(Credential? credential) =>
      encodeCredential(withSession(credential ?? const Credential(), null));

  Future<void> _setAuthFailed(String id, bool failed) =>
      _database.transaction(() async {
        await (_database.update(_database.instances)
              ..where((row) => row.id.equals(id)))
            .write(InstancesCompanion(authFailed: Value(failed)));
      });

  Future<RuleViolation?> _keepCredential(
    InstanceRow row,
    InstanceDraft draft,
    bool newOrigin,
    SecretChanges secrets,
  ) async {
    final module = _modules[draft.serviceType]!;
    final newlyExclusive =
        excludesBasicAuth(module, draft.authKind) &&
        !excludesBasicAuth(module, row.authKind);
    final endsSession = newOrigin || draft.authKind != row.authKind;
    if (!endsSession && !newlyExclusive) return null;

    final stored = await credential(row.id);
    if (stored == null) return null;
    final violation = _checkCredential(draft, stored);
    if (violation != null) return violation;
    if (endsSession && stored.sessionCookie != null) {
      await _writeSession(row.id, stored, null, secrets);
    }
    return null;
  }

  Future<Result<bool, RuleViolation>> _replaceCredential(
    InstanceRow row,
    InstanceDraft draft,
    Credential given,
    bool newOrigin,
    SecretChanges secrets,
  ) async {
    final id = row.id;
    Credential? stored;
    var unreadable = false;
    try {
      stored = await credential(id);
    } catch (error) {
      unreadable = true;
      _warn('A stored credential could not be read', error);
    }
    final before = stored ?? const Credential();
    final edited = _entered(given) != _entered(before);
    final keepsSession =
        !newOrigin && !edited && draft.authKind == row.authKind;
    final next = withSession(
      given,
      draft.authKind == AuthKind.quickConnect && given.sessionCookie != null
          ? given.sessionCookie
          : keepsSession
          ? stored?.sessionCookie
          : null,
    );
    final violation = _checkCredential(draft, next);
    if (violation != null) return Err(violation);

    final encoded = encodeCredential(next);
    if (unreadable || encoded != encodeCredential(before)) {
      await secrets.write(
        _key(id),
        encoded,
        previous: stored == null ? null : encodeCredential(stored),
        restorable: !unreadable,
      );
    }
    return Ok(edited);
  }

  Future<T> _changing<T>(Future<T> Function(SecretChanges secrets) change) =>
      changingSecrets(_database, _secrets, _warn, change);

  Future<void> _addPending(Iterable<String> keys) =>
      addPendingSecretDeletions(_database, keys);

  Future<void> _erase(List<String> keys) async {
    for (final key in keys) {
      try {
        await _database.transaction(() async {
          final id = key.substring(_keyPrefix.length);
          if (!await _exists(id)) await _secrets.delete(key);
          await (_database.delete(
            _database.pendingSecretDeletions,
          )..where((row) => row.secretKey.equals(key))).go();
        });
      } catch (error) {
        _warn('A deleted credential could not be erased', error);
      }
    }
  }

  void _warn(String message, Object error) =>
      _log.log(LogLevel.warning, '$message (${error.runtimeType})');

  Future<Profile> _insertProfile(String name, List<Profile> existing) async {
    final profile = Profile(
      id: newUuid(),
      name: name,
      sortOrder: _after([for (final other in existing) other.sortOrder]),
    );
    await _database
        .into(_database.profiles)
        .insert(
          ProfilesCompanion.insert(
            id: profile.id,
            name: name,
            sortOrder: Value(profile.sortOrder),
          ),
        );
    return profile;
  }

  RuleViolation? _checkProfileName(
    String name,
    List<Profile> existing, {
    String? except,
  }) {
    if (!hasValidNameLength(name)) return RuleViolation.nameLength;
    final taken = existing.any(
      (profile) => profile.id != except && isSameName(profile.name, name),
    );
    return taken ? RuleViolation.nameTaken : null;
  }

  RuleViolation? _checkDraft(
    InstanceDraft draft,
    List<_Sibling> siblings, {
    String? id,
    Set<String> kept = const {},
  }) {
    final module = _modules[draft.serviceType];
    if (module == null) return RuleViolation.unknownServiceType;
    if (!hasValidNameLength(draft.name)) return RuleViolation.nameLength;
    if (siblings.any((s) => s.id != id && isSameName(s.name, draft.name))) {
      return RuleViolation.nameTaken;
    }
    if (!isValidInstanceUrl(draft.url)) return RuleViolation.url;
    final customCa = draft.customCa;
    if (customCa != null && !fitsCustomCa(customCa)) {
      return RuleViolation.customCaTooLarge;
    }

    if (draft.links.isEmpty) return null;
    if (!module.category.linksToTargets) return RuleViolation.link;
    final linked = <ModuleCategory>{};
    for (final link in draft.links) {
      final target = siblings.where((s) => s.id == link.instanceId).firstOrNull;
      final category = _modules[target?.serviceType]?.category;
      if (target != null && category == null && kept.contains(target.id)) {
        continue;
      }
      if (category == null ||
          !isSubtitleTarget(category) ||
          !linked.add(category)) {
        return RuleViolation.link;
      }
    }
    return null;
  }

  RuleViolation? _checkCredential(InstanceDraft draft, Credential credential) {
    if (!credential.customHeaders.keys.every(isValidHeaderName)) {
      return RuleViolation.headerName;
    }
    final module = _modules[draft.serviceType]!;
    return excludesBasicAuth(module, draft.authKind) && hasBasicAuth(credential)
        ? RuleViolation.basicAuthWithApiKey
        : null;
  }

  Future<void> _insertLinks(String instanceId, List<InstanceLink> links) async {
    for (final link in links) {
      await _database
          .into(_database.instanceLinks)
          .insert(
            InstanceLinksCompanion.insert(
              instanceId: instanceId,
              type: link.type,
              targetInstanceId: link.instanceId,
            ),
          );
    }
  }

  Future<InstanceRow?> _instanceRow(String id) => (_database.select(
    _database.instances,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<bool> _exists(String id) async {
    final table = _database.instances;
    final query = _database.selectOnly(table)
      ..addColumns([table.id])
      ..where(table.id.equals(id));
    return await query.getSingleOrNull() != null;
  }

  Future<List<_Sibling>> _siblings(String profileId) {
    final table = _database.instances;
    final name = storedBytes(table.name);
    final serviceType = storedBytes(table.serviceType);
    final sortOrder = storedNumber(table.sortOrder);
    final query = _database.selectOnly(table)
      ..addColumns([table.id, name, serviceType, sortOrder])
      ..where(table.profileId.equals(profileId));
    return query
        .map(
          (row) => (
            id: row.read(table.id)!,
            name: textOf(row.read(name)!),
            serviceType: textOf(row.read(serviceType)!),
            sortOrder: row.read(sortOrder)!,
          ),
        )
        .get();
  }

  Future<Set<String>> _linkTargets(String id) async {
    final table = _database.instanceLinks;
    final query = _database.selectOnly(table)
      ..addColumns([table.targetInstanceId])
      ..where(table.instanceId.equals(id));
    return {
      for (final row in await query.get()) row.read(table.targetInstanceId)!,
    };
  }

  Future<List<InstanceLinkRow>> _linkRows(List<String> instanceIds) =>
      (_database.select(_database.instanceLinks)
            ..where((link) => link.instanceId.isIn(instanceIds))
            ..orderBy([
              (link) => OrderingTerm(expression: link.targetInstanceId),
            ]))
          .get();

  Instance _instance(InstanceRow row, List<InstanceLinkRow> links) {
    final lastProbe = row.lastProbe;
    return Instance(
      id: row.id,
      profileId: row.profileId,
      name: row.name,
      serviceType: row.serviceType,
      url: Uri.parse(row.url),
      authKind: row.authKind,
      authFailed: row.authFailed,
      certPin: row.certPin,
      customCa: row.customCa,
      enabled: row.enabled,
      sortOrder: row.sortOrder,
      detectedVersion: row.detectedVersion,
      lastProbe: lastProbe == null ? null : decodeProbeSnapshot(lastProbe),
      unsupportedVersion: row.unsupportedVersion,
      links: [
        for (final link in links)
          if (link.instanceId == row.id)
            InstanceLink(type: link.type, instanceId: link.targetInstanceId),
      ],
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  static const _keyPrefix = 'cred/';

  static String _key(String instanceId) => '$_keyPrefix$instanceId';

  static int _after(List<int> sortOrders) =>
      sortOrders.fold(0, (next, order) => order >= next ? order + 1 : next);

  static void _require(bool exists, String id) {
    if (!exists) throw ArgumentError.value(id, 'id', 'does not exist');
  }
}
