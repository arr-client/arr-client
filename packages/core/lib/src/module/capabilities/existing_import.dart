import '../../models/add_candidate.dart';
import '../../models/add_choices.dart';
import '../../models/item_ref.dart';
import '../../models/unmapped_folder.dart';
import '../service_result.dart';
import 'lookup_provider.dart';

abstract interface class ExistingImport implements LookupProvider {
  ServiceResult<List<ImportRoot>> importRoots();

  ServiceResult<ItemRef> addExisting(
    AddCandidate candidate,
    AddChoices choices,
    UnmappedFolder folder,
  );
}
