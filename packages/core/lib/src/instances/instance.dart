import '../module/service_failure.dart';
import 'auth_kind.dart';
import 'instance_link.dart';
import 'probe_snapshot.dart';

final class Instance {
  const Instance({
    required this.id,
    required this.profileId,
    required this.name,
    required this.serviceType,
    required this.url,
    required this.authKind,
    required this.createdAt,
    required this.updatedAt,
    this.certPin,
    this.customCa,
    this.detectedVersion,
    this.lastProbe,
    this.unsupportedVersion,
    this.authFailed = false,
    this.enabled = true,
    this.sortOrder = 0,
    this.links = const [],
  });

  final String id;

  final String profileId;

  final String name;

  final String serviceType;

  final Uri url;

  final AuthKind authKind;

  final bool authFailed;

  AuthFailed get authFailure => AuthFailed(authKind: authKind);

  final String? certPin;

  final String? customCa;

  final bool enabled;

  final int sortOrder;

  final String? detectedVersion;

  final ProbeSnapshot? lastProbe;

  final String? unsupportedVersion;

  final List<InstanceLink> links;

  bool get isUsable => unsupportedVersion == null && lastProbe != null;

  final DateTime createdAt;

  final DateTime updatedAt;
}
