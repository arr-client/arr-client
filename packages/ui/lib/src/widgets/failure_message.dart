import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import '../l10n/generated/ui_localizations.dart';

String failureMessage(BuildContext context, ServiceFailure failure) {
  final l10n = UiLocalizations.of(context);
  return switch (failure) {
    Unreachable(networkNotCovered: true) => [
      l10n.failureUnreachable,
      l10n.failureUnreachableNotCovered,
    ].join('\n'),
    Unreachable() => l10n.failureUnreachable,
    DnsFailure() => l10n.failureDns,
    CertificateUntrusted() => l10n.failureCertificateUntrusted,
    CertificateChanged() => l10n.failureCertificateChanged,
    AuthFailed(:final hint, :final authKind) => [
      switch (authKind) {
        AuthKind.apiKey => l10n.failureAuthApiKey,
        AuthKind.userPassword => l10n.failureAuthUserPassword,
        AuthKind.mediaServerAccount => l10n.failureAuthAccount,
        AuthKind.none || null => l10n.failureAuth,
      },
      if (hint != null) hint(context),
    ].join('\n'),
    Forbidden() => l10n.failureForbidden,
    WrongService() => l10n.failureWrongService,
    ProxyInterception() => l10n.failureProxy,
    Redirected(:final host?) => l10n.failureRedirectedTo(host),
    Redirected() => l10n.failureRedirected,
    HostRejected() => l10n.failureHostRejected,
    UnsupportedVersion(:final version?) => l10n.failureUnsupportedVersionNumber(
      version,
    ),
    UnsupportedVersion() => l10n.failureUnsupportedVersion,
    WritesRefused() => l10n.failureWritesRefused,
    PermissionDenied() => l10n.failureLocalNetworkPermission,
    NotReady(:final reason) => reason(context),
    NotFound() => l10n.failureNotFound,
    Conflict(messages: []) => l10n.failureConflict,
    Conflict(:final messages) => l10n.failureConflictMessages(
      messages.join('\n'),
    ),
    Validation(messages: []) => l10n.failureValidation,
    Validation(:final messages) => l10n.failureValidationMessages(
      messages.join('\n'),
    ),
    ServerError(:final statusCode, :final message) => [
      statusCode == null
          ? l10n.failureServer
          : l10n.failureServerStatus('$statusCode'),
      ?message,
    ].join('\n'),
    MalformedResponse() => l10n.failureMalformed,
    OutcomeUnknown() => l10n.failureOutcomeUnknown,
  };
}
