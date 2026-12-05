import '../instances/auth_kind.dart';
import 'localized_text.dart';

final class AuthNote {
  const AuthNote({
    required this.authKind,
    required this.text,
    this.onlyWithBasicAuth = false,
  });

  final AuthKind authKind;

  final LocalizedText text;

  final bool onlyWithBasicAuth;
}
