import 'dart:io';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:platform_local_network/platform_local_network.dart';

typedef HostLookup = Future<List<InternetAddress>> Function(String host);

final class DeviceLocalNetworkPermission implements LocalNetworkPermission {
  DeviceLocalNetworkPermission({
    this._platform = const LocalNetworkPlatform(),
    this._lookup = InternetAddress.lookup,
  });

  final LocalNetworkPlatform _platform;
  final HostLookup _lookup;

  @override
  Future<LocalNetworkPermissionState> status(String host) async {
    final snapshot = await _platform.snapshot();
    if (!snapshot.enforced) return LocalNetworkPermissionState.notRequired;
    final lanRoutes = snapshot.lanRoutes;
    if (!await _isLocal(host, lanRoutes ?? const [], snapshot.vpnRoutes)) {
      return LocalNetworkPermissionState.notRequired;
    }
    if (lanRoutes == null) return LocalNetworkPermissionState.notCovered;
    return snapshot.granted
        ? LocalNetworkPermissionState.granted
        : LocalNetworkPermissionState.denied;
  }

  @override
  Future<LocalNetworkPermissionState> request(String host) async {
    final current = await status(host);
    if (current != LocalNetworkPermissionState.denied) return current;
    return await _platform.requestPermission()
        ? LocalNetworkPermissionState.granted
        : LocalNetworkPermissionState.denied;
  }

  Future<bool> _isLocal(
    String host,
    List<NetworkRoute> lanRoutes,
    List<NetworkRoute> vpnRoutes,
  ) async {
    var name = host.toLowerCase();
    if (name.startsWith('[') && name.endsWith(']')) {
      name = name.substring(1, name.length - 1);
    }
    if (name.contains(':')) name = name.split('%').first;
    if (name.endsWith('.')) name = name.substring(0, name.length - 1);

    final literal = InternetAddress.tryParse(name);
    if (literal == null && name.endsWith('.local')) return true;

    final List<InternetAddress> addresses;
    try {
      addresses = literal != null ? [literal] : await _lookup(name);
    } on SocketException {
      return false;
    }
    return addresses.any((address) {
      final bytes = _unmapped(address.rawAddress);
      return _isLocalAddress(bytes, lanRoutes) && !_viaVpn(bytes, vpnRoutes);
    });
  }

  static Uint8List _unmapped(Uint8List bytes) =>
      bytes.length == 16 && _samePrefix(bytes, _mappedIpv4, 96)
      ? bytes.sublist(12)
      : bytes;

  static final _mappedIpv4 = InternetAddress('::ffff:0.0.0.0').rawAddress;

  static final _localRanges = [
    for (final (address, prefixLength) in const [
      ('10.0.0.0', 8),
      ('172.16.0.0', 12),
      ('192.168.0.0', 16),
      ('169.254.0.0', 16),
      ('100.64.0.0', 10),
      ('224.0.0.0', 4),
      ('255.255.255.255', 32),
      ('fe80::', 10),
      ('ff00::', 8),
    ])
      NetworkRoute(InternetAddress(address).rawAddress, prefixLength),
  ];

  static bool _isLocalAddress(Uint8List bytes, List<NetworkRoute> lanRoutes) =>
      _localRanges.any((range) => _covers(range, bytes)) ||
      bytes.length == 16 &&
          lanRoutes.any(
            (route) => route.prefixLength > 0 && _covers(route, bytes),
          );

  static bool _viaVpn(Uint8List bytes, List<NetworkRoute> vpnRoutes) {
    NetworkRoute? best;
    for (final route in vpnRoutes) {
      if (_covers(route, bytes) &&
          (best == null || route.prefixLength > best.prefixLength)) {
        best = route;
      }
    }
    return best != null && !best.excluded;
  }

  static bool _covers(NetworkRoute route, Uint8List bytes) =>
      route.address.length == bytes.length &&
      _samePrefix(bytes, route.address, route.prefixLength);

  static bool _samePrefix(Uint8List a, Uint8List b, int bits) {
    for (var i = 0; i * 8 < bits; i++) {
      final left = bits - i * 8;
      final mask = left >= 8 ? 0xff : 0xff << (8 - left);
      if ((a[i] ^ b[i]) & mask != 0) return false;
    }
    return true;
  }
}
