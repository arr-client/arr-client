/// The system's document screens behind app lock. Coming back from one is
/// coming back to the app: what was under way goes on once unlocked.
library;

import 'dart:typed_data';

import '../../features/settings/backup/setup_documents.dart';
import 'app_lock_controller.dart';

final class LockedDocuments implements SetupDocuments {
  const LockedDocuments(this._documents, this._lock);

  final SetupDocuments _documents;
  final AppLockController _lock;

  /// Opens the screen only over an unlocked app: an export prepared before the
  /// app was left must not be offered to whoever finds it locked.
  @override
  Future<bool> save(String name, Uint8List bytes) async {
    await _lock.unlocked;
    return _documents.save(name, bytes);
  }

  /// Hands the chosen file on only once unlocked, so that no import starts
  /// behind the lock.
  @override
  Future<Uint8List?> open() async {
    await _lock.unlocked;
    final bytes = await _documents.open();
    await _lock.unlocked;
    return bytes;
  }
}
