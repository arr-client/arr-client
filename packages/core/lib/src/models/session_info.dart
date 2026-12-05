import 'service_permission.dart';

final class SessionInfo {
  const SessionInfo({required this.permissions});

  final Set<ServicePermission> permissions;
}
