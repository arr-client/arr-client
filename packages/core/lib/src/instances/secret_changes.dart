library;

import 'package:drift/drift.dart';

import '../secrets/secret_store.dart';
import '../storage/database.dart';

typedef SecretWarning = void Function(String message, Object error);

Future<T> changingSecrets<T>(
  AppDatabase database,
  SecretStore store,
  SecretWarning warn,
  Future<T> Function(SecretChanges secrets) change,
) async {
  final secrets = SecretChanges._(store, warn);
  try {
    return await database.transaction(() async {
      try {
        return await change(secrets);
      } catch (_) {
        await secrets._undo();
        rethrow;
      }
    });
  } catch (_) {
    await secrets._undo();
    try {
      await addPendingSecretDeletions(database, secrets._notErased);
    } catch (error) {
      warn('A credential left behind could not be noted', error);
    }
    rethrow;
  }
}

Future<void> addPendingSecretDeletions(
  AppDatabase database,
  Iterable<String> keys,
) async {
  for (final key in keys) {
    await database
        .into(database.pendingSecretDeletions)
        .insert(
          PendingSecretDeletionsCompanion.insert(secretKey: key),
          mode: InsertMode.insertOrIgnore,
        );
  }
}

final class SecretChanges {
  SecretChanges._(this._secrets, this._warn);

  final SecretStore _secrets;
  final SecretWarning _warn;
  final _previous = <String, String?>{};

  final _notErased = <String>[];

  Future<void> write(
    String key,
    String value, {
    required String? previous,
    bool restorable = true,
  }) {
    if (restorable) _previous.putIfAbsent(key, () => previous);
    return _secrets.write(key, value);
  }

  Future<void> delete(String key, {required String previous}) {
    _previous.putIfAbsent(key, () => previous);
    return _secrets.delete(key);
  }

  Future<void> _undo() async {
    final changed = Map.of(_previous);
    _previous.clear();
    for (final MapEntry(:key, value: previous) in changed.entries) {
      try {
        if (previous == null) {
          await _secrets.delete(key);
        } else {
          await _secrets.write(key, previous);
        }
      } catch (error) {
        if (previous == null) _notErased.add(key);
        _warn('A credential could not be put back', error);
      }
    }
  }
}
