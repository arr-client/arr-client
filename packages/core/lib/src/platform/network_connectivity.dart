import 'network_status.dart';

abstract interface class NetworkConnectivity {
  Future<NetworkStatus> current();

  Stream<NetworkStatus> get changes;
}
