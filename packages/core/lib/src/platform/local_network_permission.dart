import 'local_network_permission_state.dart';

abstract interface class LocalNetworkPermission {
  Future<LocalNetworkPermissionState> status(String host);

  Future<LocalNetworkPermissionState> request(String host);
}
