import '../instances/probe_snapshot.dart';
import '../module/probe_result.dart';
import '../module/service_module.dart';

final class ModuleRegistry {
  ModuleRegistry(Iterable<ServiceModule> modules) {
    for (final module in modules) {
      if (_modules.containsKey(module.id)) {
        throw ArgumentError.value(module.id, 'modules', 'registered twice');
      }
      _modules[module.id] = module;
    }
  }

  final _modules = <String, ServiceModule>{};

  Iterable<ServiceModule> get modules => _modules.values;

  ServiceModule? operator [](String serviceType) => _modules[serviceType];

  ProbeSnapshot snapshotOf(String serviceType, ProbeResult probe) {
    final module = _modules[serviceType];
    if (module == null) {
      throw ArgumentError.value(serviceType, 'serviceType', 'not registered');
    }
    return ProbeSnapshot(
      product: probe.product,
      version: probe.version,
      capabilities: module.capabilitiesFor(probe, probe.session),
      permissions: probe.session?.permissions ?? const {},
      newerThanTested: probe.newerThanTested,
    );
  }
}
