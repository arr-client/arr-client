library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';

typedef FailureText = ({String title, String message});

FailureText testFailureText(
  BuildContext context,
  ServiceFailure failure, {
  required String service,
  required AuthKind authKind,
  bool httpsAdded = false,
}) {
  final strings = AppLocalizations.of(context);
  String shared() => failureMessage(context, failure);
  FailureText text(String title, [String? message]) =>
      (title: title, message: message ?? shared());
  return switch (failure) {
    Unreachable(:final connectionFailed, :final networkNotCovered) => text(
      strings.testUnreachableTitle,
      [
        strings.testUnreachable,
        if (httpsAdded && connectionFailed) strings.testUnreachableHttpsAdded,
        if (networkNotCovered)
          UiLocalizations.of(context).failureUnreachableNotCovered,
      ].join('\n'),
    ),
    DnsFailure() => text(strings.testDnsTitle),
    CertificateUntrusted() => text(
      strings.testCertificateUntrustedTitle,
      strings.testCertificateUntrusted,
    ),
    CertificateChanged() => text(
      strings.testCertificateChangedTitle,
      strings.testCertificateChanged,
    ),
    AuthFailed(:final hint) => (
      title: authKind == AuthKind.apiKey
          ? strings.testApiKeyRejectedTitle
          : strings.testSignInRejectedTitle,
      message: [
        switch (authKind) {
          AuthKind.apiKey => strings.testApiKeyRejected,
          AuthKind.quickConnect => strings.testQuickConnectRejected,
          _ => strings.testSignInRejected,
        },
        if (hint != null) hint(context),
      ].join('\n'),
    ),
    Forbidden() => text(strings.testForbiddenTitle),
    WrongService() => text(
      strings.testWrongServiceTitle(service),
      strings.testWrongService(service),
    ),
    ProxyInterception() => text(strings.testProxyTitle),
    Redirected() => text(strings.testRedirectedTitle),
    HostRejected() => text(strings.testHostRejectedTitle),
    UnsupportedVersion() => text(strings.testVersionTitle),
    PermissionDenied() => text(strings.testPermissionTitle),
    ServerError() => text(strings.testServerErrorTitle),
    MalformedResponse() => text(strings.testMalformedTitle),
    Validation() => text(strings.testValidationTitle),
    NotFound() ||
    Conflict() ||
    WritesRefused() ||
    NotReady() ||
    RenamingRefused() ||
    PartlyDeleted() ||
    OutcomeUnknown() => text(strings.testFailedTitle),
  };
}
