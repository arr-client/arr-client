library;

import 'dart:convert';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../onboarding/certificate/certificate_widgets.dart';
import 'trust_change.dart';

String fileName(String name) => serverText(name) ?? '';

String listedName(AppLocalizations strings, InstanceImport instance) {
  final name = fileName(instance.name);
  return switch (instance.previousName) {
    final saved? when saved != instance.name => strings.importSavedAs(
      name,
      fileName(saved),
    ),
    _ => name,
  };
}

List<InstanceImport> trustingInstances(ImportPreview preview) {
  int rank(InstanceImport instance) => switch (instance.signIn) {
    SignInFate.kept => 0,
    SignInFate.fromFile => 1,
    SignInFate.removed || SignInFate.none => 2,
  };
  final adding = [
    for (final instance in preview.instances)
      if (instance.addsTrust) instance,
  ];
  return [
    for (var wanted = 0; wanted <= 2; wanted++)
      ...adding.where((instance) => rank(instance) == wanted),
  ];
}

class AuthorityCertificates extends StatelessWidget {
  const AuthorityCertificates(this.pem, {required this.label, super.key});

  final String pem;

  final String label;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return switch (readCertificateAuthority(utf8.encode(pem))) {
      Err() => Text(strings.importAuthorityUnreadable),
      Ok(:final value) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final certificate in value.certificates) ...[
            CertificateDetails(certificate),
            const SizedBox(height: 4),
            Fingerprint(label: label, sha256: certificate.sha256, copy: false),
            const SizedBox(height: 12),
          ],
        ],
      ),
    };
  }
}

class TrustWarning extends StatelessWidget {
  const TrustWarning(this.instance, {required this.profile, super.key});

  final InstanceImport instance;

  final String profile;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final name = fileName(instance.name);
    final previousPin = instance.previousCertPin;
    final previousCa = instance.previousCustomCa;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CertificateWarning(
          [
            strings.importTrustService(
              name,
              fileName(profile),
              '${instance.url}',
            ),
            if (instance.previousName case final saved?)
              strings.importServiceReplaces(fileName(saved)),
            switch (instance.signIn) {
              SignInFate.kept => strings.importTrustKept,
              SignInFate.fromFile => strings.importTrustFromFile,
              SignInFate.removed => strings.importTrustRemoved,
              SignInFate.none =>
                instance.action == ImportAction.add
                    ? strings.importTrustNoSignIn
                    : strings.importTrustNoSignInSaved,
            },
          ].join('\n\n'),
          danger: true,
        ),
        if (instance.certPin case final pin? when instance.addsPin) ...[
          const SizedBox(height: 12),
          Text(strings.importPinMeaning),
          const SizedBox(height: 8),
          Fingerprint(
            label: pin == previousPin
                ? strings.importPinForNewAddress
                : strings.importPinNew,
            sha256: pin,
          ),
          if (previousPin != null && previousPin != pin) ...[
            const SizedBox(height: 8),
            Fingerprint(
              label: strings.importPinNow,
              sha256: previousPin,
              copy: false,
            ),
          ],
        ],
        if (instance.customCa case final ca? when instance.addsAuthority) ...[
          const SizedBox(height: 12),
          Text(strings.importAuthorityMeaning),
          const SizedBox(height: 8),
          AuthorityCertificates(
            ca,
            label: ca == previousCa
                ? strings.importAuthorityForNewAddress
                : strings.importAuthorityNew,
          ),
          if (previousCa != null && previousCa != ca) ...[
            Text(strings.importAuthorityReplaced),
            const SizedBox(height: 8),
            AuthorityCertificates(
              previousCa,
              label: strings.importAuthorityNow,
            ),
          ],
        ],
      ],
    );
  }
}
