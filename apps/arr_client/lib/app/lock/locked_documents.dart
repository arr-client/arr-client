library;

import 'dart:typed_data';

import '../../features/settings/backup/setup_documents.dart';
import 'app_lock_controller.dart';

final class LockedDocuments implements SetupDocuments {
  const LockedDocuments(this._documents, this._lock);

  final SetupDocuments _documents;
  final AppLockController _lock;

  @override
  Future<bool> save(String name, Uint8List bytes) async {
    await _lock.unlocked;
    return _documents.save(name, bytes);
  }

  @override
  Future<Uint8List?> open() async {
    await _lock.unlocked;
    final bytes = await _documents.open();
    await _lock.unlocked;
    return bytes;
  }
}
