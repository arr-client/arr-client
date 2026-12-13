import '../instances/auth_kind.dart';
import '../network/certificate_info.dart';
import 'localized_text.dart';

sealed class ServiceFailure {
  const ServiceFailure();

  LocalizedText? get hint => null;
}

final class Unreachable extends ServiceFailure {
  const Unreachable({
    this.connectionFailed = false,
    this.networkNotCovered = false,
  });

  final bool connectionFailed;

  final bool networkNotCovered;
}

final class DnsFailure extends ServiceFailure {
  const DnsFailure();
}

final class CertificateUntrusted extends ServiceFailure {
  const CertificateUntrusted(this.certificate);

  final CertificateInfo certificate;
}

final class CertificateChanged extends ServiceFailure {
  const CertificateChanged(this.certificate);

  final CertificateInfo certificate;
}

final class AuthFailed extends ServiceFailure {
  const AuthFailed({this.hint, this.authKind});

  @override
  final LocalizedText? hint;

  final AuthKind? authKind;

  AuthFailed named(AuthKind kind) =>
      authKind == null ? AuthFailed(hint: hint, authKind: kind) : this;
}

final class Forbidden extends ServiceFailure {
  const Forbidden();
}

final class WrongService extends ServiceFailure {
  const WrongService();
}

final class ProxyInterception extends ServiceFailure {
  const ProxyInterception();
}

final class Redirected extends ServiceFailure {
  const Redirected({this.host});

  final String? host;
}

final class HostRejected extends ServiceFailure {
  const HostRejected();
}

final class UnsupportedVersion extends ServiceFailure {
  const UnsupportedVersion({this.version, required this.minimum});

  final String? version;

  final String minimum;
}

final class WritesRefused extends ServiceFailure {
  const WritesRefused();
}

final class PermissionDenied extends ServiceFailure {
  const PermissionDenied();
}

final class NotReady extends ServiceFailure {
  const NotReady(this.reason);

  final LocalizedText reason;
}

final class RenamingRefused extends ServiceFailure {
  const RenamingRefused({this.unread});

  final ServiceFailure? unread;
}

final class PartlyDeleted extends ServiceFailure {
  const PartlyDeleted({
    required this.deleted,
    required this.notSent,
    required this.cause,
  });

  final int deleted;
  final int notSent;
  final ServiceFailure cause;
}

final class NotFound extends ServiceFailure {
  const NotFound({this.hint});

  @override
  final LocalizedText? hint;
}

final class Conflict extends ServiceFailure {
  const Conflict([this.messages = const []]);

  final List<String> messages;
}

final class Validation extends ServiceFailure {
  const Validation(this.messages, {this.hint});

  final List<String> messages;

  @override
  final LocalizedText? hint;
}

final class ServerError extends ServiceFailure {
  const ServerError({this.statusCode, this.message, this.hint});

  final int? statusCode;

  final String? message;

  @override
  final LocalizedText? hint;
}

final class MalformedResponse extends ServiceFailure {
  const MalformedResponse({this.tooLarge = false});

  final bool tooLarge;
}

final class OutcomeUnknown extends ServiceFailure {
  const OutcomeUnknown({this.searchNotSent = false});

  final bool searchNotSent;
}
