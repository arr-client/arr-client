import 'package:flutter/services.dart';

import 'local_network_snapshot.dart';
import 'network_route.dart';

class LocalNetworkPlatform {
  const LocalNetworkPlatform();

  static const _channel = MethodChannel('io.github.arrclient/local_network');

  Future<LocalNetworkSnapshot> snapshot() async {
    final values = (await _channel.invokeMapMethod<String, Object?>(
      'snapshot',
    ))!;
    if (values['enforced'] == false) {
      return const LocalNetworkSnapshot.notEnforced();
    }
    return LocalNetworkSnapshot(
      granted: values['granted']! as bool,
      lanRoutes: switch (values['lanRoutes']) {
        final List<Object?> routes => _routes(routes),
        _ => null,
      },
      vpnRoutes: _routes(values['vpnRoutes']! as List<Object?>),
    );
  }

  Future<bool> requestPermission() async =>
      (await _channel.invokeMethod<bool>('requestPermission'))!;

  Future<bool> openSettings() async =>
      (await _channel.invokeMethod<bool>('openSettings')) ?? false;

  static List<NetworkRoute> _routes(List<Object?> values) => [
    for (final route in values.cast<Map<Object?, Object?>>())
      NetworkRoute(
        route['address']! as Uint8List,
        route['prefixLength']! as int,
        excluded: route['excluded']! as bool,
      ),
  ];
}
