/// What an import would do, before anything changes (spec story 13,
/// scenario 2).
library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../onboarding/certificate/certificate_widgets.dart';
import 'trust_change.dart';
import 'trust_warnings.dart';

/// The preview of [file]: certificate trust first, then settings, then each
/// profile with its services.
class ImportPreviewView extends StatelessWidget {
  const ImportPreviewView({
    required this.file,
    required this.preview,
    required this.localProfiles,
    super.key,
  });

  final SetupFile file;
  final ImportPreview preview;

  /// The names of the profiles saved now, by id.
  final Map<String, String> localProfiles;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final names = {for (final one in preview.profiles) one.id: one.name};
    final trusting = trustingInstances(preview);
    final date = formatDay(context, file.createdAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          file.includesCredentials
              ? strings.importFromEncrypted(date)
              : strings.importFromPlain(date),
        ),
        const SizedBox(height: 8),
        Text(strings.importNothingYet),
        if (trusting.isNotEmpty) ...[
          _Heading(strings.importTrustHeading),
          Text(strings.importTrustExplanation),
          for (final instance in trusting) ...[
            const SizedBox(height: 16),
            TrustWarning(
              instance,
              key: ValueKey('trust-${instance.id}'),
              profile: names[instance.profileId] ?? '',
            ),
          ],
        ],
        _Heading(strings.importSettingsHeading),
        if (preview.preferenceChanges.isEmpty)
          Text(strings.importSettingsSame)
        else ...[
          Text(strings.importSettingsReplace),
          for (final change in preview.preferenceChanges) _Change(change),
        ],
        for (final profile in preview.profiles) ...[
          _Heading(strings.importProfile(fileName(profile.name))),
          Text(
            profile.action == ImportAction.add
                ? strings.importProfileAdded
                : strings.importProfileReplaced,
          ),
          if (profile.action == ImportAction.replace)
            if (localProfiles[profile.id] case final now?
                when now != profile.name)
              Text(strings.importNameNow(fileName(now))),
          if (profile.name != profile.nameInFile)
            Text(strings.importNameSuffixed(fileName(profile.nameInFile))),
          for (final instance in preview.instances)
            if (instance.profileId == profile.id)
              _Instance(instance, key: ValueKey('instance-${instance.id}')),
        ],
        const SizedBox(height: 24),
        if (preview.removedProfileId case final removed?) ...[
          Text(
            strings.importRemovedProfile(
              fileName(localProfiles[removed] ?? ''),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Text(strings.importKept),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    ),
  );
}

class _Change extends StatelessWidget {
  const _Change(this.change);

  final PreferenceChange change;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    String value(Object value) => switch (value) {
      AppThemeMode.system => strings.themeSystem,
      AppThemeMode.light => strings.themeLight,
      AppThemeMode.dark => strings.themeDark,
      true => strings.importSettingOn,
      _ => strings.importSettingOff,
    };
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(switch (change.setting) {
        ImportedSetting.themeMode => strings.settingsTheme,
        ImportedSetting.trueBlack => strings.importSettingTrueBlack,
        ImportedSetting.dynamicColor => strings.importSettingDynamicColor,
        ImportedSetting.loadThirdPartyArtwork => strings.thirdPartyArtwork,
      }),
      subtitle: Text(
        [
          strings.importSettingChange(value(change.from), value(change.to)),
          if (change.setting == ImportedSetting.loadThirdPartyArtwork &&
              change.to == true)
            strings.thirdPartyArtworkExplanation,
        ].join('\n'),
      ),
    );
  }
}

class _Instance extends StatelessWidget {
  const _Instance(this.instance, {super.key});

  final InstanceImport instance;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final signIn = switch (instance.signIn) {
      SignInFate.fromFile => strings.importSignInFromFile,
      SignInFate.kept =>
        instance.movesKeptSignIn
            ? strings.importSignInMoved
            : strings.importSignInKept,
      SignInFate.removed => strings.importSignInRemoved,
      SignInFate.none =>
        instance.action == ImportAction.add
            ? strings.importSignInNone
            : strings.importSignInNoneSaved,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(fileName(instance.name), style: theme.textTheme.titleMedium),
          Text(switch (instance.previousName) {
            final saved? => strings.importServiceReplaces(fileName(saved)),
            null => strings.importServiceAdded,
          }),
          if (instance.name != instance.nameInFile)
            Text(strings.importNameSuffixed(fileName(instance.nameInFile))),
          Text(strings.importAddress('${instance.url}')),
          if (instance.previousUrl case final previous?)
            Text(strings.importAddressNow('$previous')),
          if (instance.movesKeptSignIn) ...[
            const SizedBox(height: 8),
            CertificateWarning(signIn),
          ] else
            Text(signIn),
          if (instance.addsTrust) Text(strings.importTrustSeeAbove),
          if (instance.certPin case final pin? when !instance.addsPin) ...[
            const SizedBox(height: 8),
            Fingerprint(
              label: strings.importPinUnchanged,
              sha256: pin,
              copy: false,
            ),
          ],
          if (instance.customCa case final ca?
              when !instance.addsAuthority) ...[
            const SizedBox(height: 8),
            AuthorityCertificates(ca, label: strings.importAuthorityUnchanged),
          ],
          if (instance.dropsPin) Text(strings.importPinDropped),
          if (instance.dropsAuthority) Text(strings.importAuthorityDropped),
        ],
      ),
    );
  }
}
