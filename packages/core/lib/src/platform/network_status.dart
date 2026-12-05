import 'network_transport.dart';

final class NetworkStatus {
  const NetworkStatus(this.transports);

  final Set<NetworkTransport> transports;
}
