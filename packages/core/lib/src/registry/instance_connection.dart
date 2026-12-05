import '../module/service_failure.dart';

sealed class InstanceConnection {
  const InstanceConnection();
}

final class ConnectionUnknown extends InstanceConnection {
  const ConnectionUnknown();
}

final class ConnectionProbing extends InstanceConnection {
  const ConnectionProbing();
}

final class ConnectionOnline extends InstanceConnection {
  const ConnectionOnline();
}

final class ConnectionOffline extends InstanceConnection {
  const ConnectionOffline(this.failure);

  final ServiceFailure failure;
}
