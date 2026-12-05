import 'instance_import.dart';
import 'preference_change.dart';
import 'profile_import.dart';

abstract interface class ImportPreview {
  List<ProfileImport> get profiles;

  List<InstanceImport> get instances;

  List<PreferenceChange> get preferenceChanges;

  String? get removedProfileId;
}
