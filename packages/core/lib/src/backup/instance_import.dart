import 'import_action.dart';

/// What an import does with one instance. Holds no secrets.
final class InstanceImport {
  /// Creates an [InstanceImport].
  const InstanceImport({
    required this.id,
    required this.profileId,
    required this.name,
    required this.nameInFile,
    required this.action,
    required this.url,
    required this.hasCredential,
    required this.hasStoredCredential,
    this.previousName,
    this.previousUrl,
    this.certPin,
    this.customCa,
    this.previousCertPin,
    this.previousCustomCa,
  });

  /// The instance's id.
  final String id;

  /// The profile it will be in.
  final String profileId;

  /// The name it will be saved with, suffixed if that in the file is in use.
  final String name;

  /// The name the file gives it.
  final String nameInFile;

  /// Whether it is added or replaces one.
  final ImportAction action;

  /// The name of the instance saved now that this replaces, or null if it is
  /// added. The file may give it another.
  final String? previousName;

  /// The address it will have.
  final Uri url;

  /// The address it has now, if the import changes it; otherwise null.
  final Uri? previousUrl;

  /// The certificate fingerprint the file would make the app trust.
  final String? certPin;

  /// The certificate authority the file would make the app trust, PEM.
  final String? customCa;

  /// The certificate fingerprint trusted now, if the instance is replaced.
  final String? previousCertPin;

  /// The certificate authority trusted now, if the instance is replaced, PEM.
  final String? previousCustomCa;

  /// Whether the file carries sign-in details, which are then used in place of
  /// any saved here.
  final bool hasCredential;

  /// Whether sign-in details are saved now for the instance this replaces.
  /// False for one that is added: what is left under its id is not used.
  final bool hasStoredCredential;
}
