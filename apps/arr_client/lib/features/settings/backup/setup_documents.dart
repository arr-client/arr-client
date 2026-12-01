/// Saving and choosing a setup file with the system's document screens
/// (contracts/backup-format.md).
library;

import 'package:flutter/services.dart';

/// The most that is read of a chosen file: one byte more than the format
/// allows, so that a larger file is refused without being read whole.
const maximumSetupFileRead = 1024 * 1024 + 1;

/// Where the user keeps setup files.
abstract interface class SetupDocuments {
  /// Writes [bytes] to a file the user places, offering [name]. False if the
  /// user chose no place. Throws if it cannot be written.
  Future<bool> save(String name, Uint8List bytes);

  /// The first [maximumSetupFileRead] bytes of the file the user chooses, or
  /// null if none. Throws if it cannot be read.
  Future<Uint8List?> open();
}

/// [SetupDocuments] for Android, answered by `SetupDocuments.kt`. Nothing is
/// copied to the app's own directories.
final class SystemSetupDocuments implements SetupDocuments {
  const SystemSetupDocuments();

  static const channel = MethodChannel('io.github.arrclient.app/documents');

  @override
  Future<bool> save(String name, Uint8List bytes) async => (await channel
      .invokeMethod<bool>('createDocument', {'name': name, 'bytes': bytes}))!;

  @override
  Future<Uint8List?> open() => channel.invokeMethod<Uint8List>('openDocument', {
    'limit': maximumSetupFileRead,
  });
}
