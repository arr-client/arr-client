library;

import 'package:core/core.dart';

import '../../../src/l10n/generated/app_localizations.dart';

String exportProblemText(AppLocalizations strings, BackupProblem problem) =>
    switch (problem) {
      BackupProblem.passphraseTooShort => strings.backupPassphraseShort,
      BackupProblem.tooLarge => strings.exportTooLarge,
      BackupProblem.unreadableRecord => strings.exportUnreadable,
      BackupProblem.invalidContent => strings.exportInvalid,
      BackupProblem.unsupportedService => strings.exportInvalid,
      BackupProblem.notASetupFile ||
      BackupProblem.newerVersion ||
      BackupProblem.unsupportedEncryption ||
      BackupProblem.passphraseRequired ||
      BackupProblem.wrongPassphraseOrDamaged ||
      BackupProblem.outdatedPreview => strings.exportFailed,
    };

String importProblemText(AppLocalizations strings, BackupProblem problem) =>
    switch (problem) {
      BackupProblem.tooLarge => strings.importTooLarge,
      BackupProblem.notASetupFile => strings.importNotASetupFile,
      BackupProblem.newerVersion => strings.importNewerVersion,
      BackupProblem.unsupportedEncryption => strings.importUnsupported,
      BackupProblem.wrongPassphraseOrDamaged => strings.importWrongPassphrase,
      BackupProblem.invalidContent => strings.importInvalid,
      BackupProblem.unreadableRecord => strings.importUnreadable,
      BackupProblem.outdatedPreview => strings.importOutdated,
      BackupProblem.passphraseRequired ||
      BackupProblem.unsupportedService ||
      BackupProblem.passphraseTooShort => strings.importFailed,
    };
