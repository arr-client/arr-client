/// What is said when a setup cannot be exported or imported.
library;

import 'package:core/core.dart';

import '../../../src/l10n/generated/app_localizations.dart';

/// Why there is no export file.
String exportProblemText(AppLocalizations strings, BackupProblem problem) =>
    switch (problem) {
      BackupProblem.passphraseTooShort => strings.backupPassphraseShort,
      BackupProblem.tooLarge => strings.exportTooLarge,
      BackupProblem.unreadableRecord => strings.exportUnreadable,
      BackupProblem.invalidContent => strings.exportInvalid,
      // Of an import only.
      BackupProblem.notASetupFile ||
      BackupProblem.newerVersion ||
      BackupProblem.unsupportedEncryption ||
      BackupProblem.passphraseRequired ||
      BackupProblem.wrongPassphraseOrDamaged ||
      BackupProblem.outdatedPreview => strings.exportFailed,
    };

/// Why a file is not imported.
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
      // Asked for, or of an export only.
      BackupProblem.passphraseRequired ||
      BackupProblem.passphraseTooShort => strings.importFailed,
    };
