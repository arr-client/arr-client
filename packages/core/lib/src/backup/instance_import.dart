import 'import_action.dart';

final class InstanceImport {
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

  final String id;

  final String profileId;

  final String name;

  final String nameInFile;

  final ImportAction action;

  final String? previousName;

  final Uri url;

  final Uri? previousUrl;

  final String? certPin;

  final String? customCa;

  final String? previousCertPin;

  final String? previousCustomCa;

  final bool hasCredential;

  final bool hasStoredCredential;
}
