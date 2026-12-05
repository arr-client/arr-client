import '../instances/instance.dart';
import '../models/service_permission.dart';
import '../module/capability.dart';
import '../module/capability_kind.dart';
import '../module/instance_context.dart';
import '../module/service_module.dart';
import 'instance_connection.dart';

final class ActiveInstance {
  ActiveInstance({
    required this.module,
    required this.context,
    required this._isCurrent,
    this.connection = const ConnectionUnknown(),
    Map<CapabilityKind, Capability>? built,
  }) : _built = built ?? {};

  final ServiceModule module;

  final InstanceContext context;

  final InstanceConnection connection;

  final bool Function() _isCurrent;
  final Map<CapabilityKind, Capability> _built;

  Instance get instance => context.instance;

  bool get isCurrent => _isCurrent();

  Set<CapabilityKind> get capabilities => instance.unsupportedVersion != null
      ? const {}
      : instance.lastProbe?.capabilities ?? const {};

  Set<ServicePermission> get permissions =>
      instance.lastProbe?.permissions ?? const {};

  T? capability<T extends Capability>(CapabilityKind<T> kind) {
    if (!capabilities.contains(kind)) return null;
    final known = _built[kind];
    if (known != null) return known as T;
    final made = kind.of(module, context);
    if (made != null) _built[kind] = made;
    return made;
  }

  ActiveInstance withConnection(InstanceConnection connection) =>
      ActiveInstance(
        module: module,
        context: context,
        isCurrent: _isCurrent,
        connection: connection,
        built: _built,
      );
}
