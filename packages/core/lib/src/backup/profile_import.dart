import 'import_action.dart';

final class ProfileImport {
  const ProfileImport({
    required this.id,
    required this.name,
    required this.nameInFile,
    required this.action,
  });

  final String id;

  final String name;

  final String nameInFile;

  final ImportAction action;
}
