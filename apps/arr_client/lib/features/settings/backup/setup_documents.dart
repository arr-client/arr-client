library;

import 'package:flutter/services.dart';

const maximumSetupFileRead = 1024 * 1024 + 1;

abstract interface class SetupDocuments {
  Future<bool> save(String name, Uint8List bytes);

  Future<Uint8List?> open();
}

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
