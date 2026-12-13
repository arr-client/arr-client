import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import '../l10n/generated/ui_localizations.dart';

String failureMessage(BuildContext context, ServiceFailure failure) {
  final l10n = UiLocalizations.of(context);
  final message = switch (failure) {
    Unreachable(networkNotCovered: true) => [
      l10n.failureUnreachable,
      l10n.failureUnreachableNotCovered,
    ].join('\n'),
    Unreachable() => l10n.failureUnreachable,
    DnsFailure() => l10n.failureDns,
    CertificateUntrusted() => l10n.failureCertificateUntrusted,
    CertificateChanged() => l10n.failureCertificateChanged,
    AuthFailed(:final authKind) => switch (authKind) {
      AuthKind.apiKey => l10n.failureAuthApiKey,
      AuthKind.userPassword => l10n.failureAuthUserPassword,
      AuthKind.mediaServerAccount => l10n.failureAuthAccount,
      AuthKind.quickConnect => l10n.failureAuthQuickConnect,
      AuthKind.none || null => l10n.failureAuth,
    },
    Forbidden() => l10n.failureForbidden,
    WrongService() => l10n.failureWrongService,
    ProxyInterception() => l10n.failureProxy,
    Redirected(:final host?) => l10n.failureRedirectedTo(host),
    Redirected() => l10n.failureRedirected,
    HostRejected() => l10n.failureHostRejected,
    UnsupportedVersion(:final version?, :final minimum) =>
      l10n.failureUnsupportedVersionNumber(version, minimum),
    UnsupportedVersion(:final minimum) => l10n.failureUnsupportedVersion(
      minimum,
    ),
    WritesRefused() => l10n.failureWritesRefused,
    PermissionDenied() => l10n.failureLocalNetworkPermission,
    NotReady(:final reason) => reason(context),
    RenamingRefused(unread: null) => l10n.failureRenamingOff,
    RenamingRefused(:final unread?) => l10n.failureRenamingUnread(
      failureMessage(context, unread),
    ),
    PartlyDeleted(:final deleted, :final notSent, :final cause) => [
      cause is OutcomeUnknown
          ? l10n.failureDeletedSomeUnknown(deleted, deleted + notSent + 1)
          : l10n.failureDeletedSome(deleted, deleted + notSent + 1),
      failureMessage(context, cause),
      l10n.failureDeletionsNotSent(notSent),
    ].join('\n'),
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
  return [message, ?failure.hint?.call(context)].join('\n');
}
