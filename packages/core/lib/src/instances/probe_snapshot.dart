import '../models/service_permission.dart';
import '../module/capability_kind.dart';

final class ProbeSnapshot {
  const ProbeSnapshot({
    required this.product,
    required this.version,
    required this.capabilities,
    this.permissions = const {},
    this.newerThanTested = false,
  });

  final String product;

  final String version;

  final Set<CapabilityKind> capabilities;

  final Set<ServicePermission> permissions;

  final bool newerThanTested;
}
