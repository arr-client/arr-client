import 'package:flutter/services.dart';

abstract interface class IncomingShares {
  Future<String?> launchedWith();

  void listen(void Function(String text) onArrival);

  void close();
}

final class NoIncomingShares implements IncomingShares {
  const NoIncomingShares();

  @override
  Future<String?> launchedWith() async => null;

  @override
  void listen(void Function(String text) onArrival) {}

  @override
  void close() {}
}

final class SystemIncomingShares implements IncomingShares {
  SystemIncomingShares();

  static const channel = MethodChannel('io.github.arrclient.app/incoming');

  @override
  Future<String?> launchedWith() async {
    try {
      return await channel.invokeMethod<String>('launchedWith');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  void listen(void Function(String text) onArrival) {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'arrived' && call.arguments is String) {
        onArrival(call.arguments as String);
      }
      return null;
    });
  }

  @override
  void close() => channel.setMethodCallHandler(null);
}
