import '../instances/auth_kind.dart';
import '../instances/credential.dart';
import '../instances/instance.dart';

final class ConnectionSettings {
  const ConnectionSettings({
    required this.url,
    required this.authKind,
    this.credential = const Credential(),
    this.certPin,
    this.customCa,
  });

  ConnectionSettings.saved(Instance instance, Credential? credential)
    : this(
        url: instance.url,
        authKind: instance.authKind,
        credential: credential ?? const Credential(),
        certPin: instance.certPin,
        customCa: instance.customCa,
      );

  final Uri url;

  final AuthKind authKind;

  final Credential credential;

  final String? certPin;

  final String? customCa;
}
