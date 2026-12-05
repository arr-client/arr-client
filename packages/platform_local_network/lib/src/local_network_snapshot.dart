import 'network_route.dart';

final class LocalNetworkSnapshot {
  const LocalNetworkSnapshot({
    required this.granted,
    required this.lanRoutes,
    this.vpnRoutes = const [],
  }) : enforced = true;

  const LocalNetworkSnapshot.notEnforced()
    : enforced = false,
      granted = true,
      lanRoutes = null,
      vpnRoutes = const [];

  final bool enforced;

  final bool granted;

  final List<NetworkRoute>? lanRoutes;

  final List<NetworkRoute> vpnRoutes;
}
