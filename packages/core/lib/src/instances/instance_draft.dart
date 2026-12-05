import 'auth_kind.dart';
import 'instance_link.dart';
import 'probe_snapshot.dart';

final class InstanceDraft {
  const InstanceDraft({
    required this.name,
    required this.serviceType,
    required this.url,
    required this.authKind,
    this.acceptedCertPin,
    this.removeCertPin = false,
    this.customCa,
    this.probe,
    this.authRejected = false,
    this.enabled = true,
    this.links = const [],
  });

  final String name;

  final String serviceType;

  final Uri url;

  final AuthKind authKind;

  final String? acceptedCertPin;

  final bool removeCertPin;

  final String? customCa;

  final ProbeSnapshot? probe;

  final bool authRejected;

  final bool enabled;

  final List<InstanceLink> links;
}
