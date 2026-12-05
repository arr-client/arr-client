import '../models/session_info.dart';
import 'capability.dart';
import 'capability_kind.dart';
import 'instance_context.dart';
import 'module_descriptor.dart';
import 'module_screen.dart';
import 'probe_result.dart';
import 'service_result.dart';
import 'session_handler.dart';

abstract interface class ServiceModule {
  String get id;

  ModuleDescriptor get descriptor;

  SessionHandler? get sessionHandler;

  ServiceResult<ProbeResult> probe(InstanceContext context);

  Set<CapabilityKind> capabilitiesFor(ProbeResult probe, SessionInfo? session);

  T? capability<T extends Capability>(InstanceContext context);

  List<ModuleScreen> routes();
}
