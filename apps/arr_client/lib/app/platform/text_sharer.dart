import 'package:flutter/services.dart';

abstract interface class TextSharer {
  Future<void> share(String text);
}

final class SystemTextSharer implements TextSharer {
  const SystemTextSharer();

  static const channel = MethodChannel('io.github.arrclient.app/share');

  @override
  Future<void> share(String text) =>
      channel.invokeMethod<void>('shareText', text);
}
