import 'instance_link_type.dart';

final class InstanceLink {
  const InstanceLink({required this.type, required this.instanceId});

  final InstanceLinkType type;

  final String instanceId;
}
