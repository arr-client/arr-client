import '../../models/import_list.dart';
import '../service_result.dart';
import 'lookup_provider.dart';

abstract interface class ImportLists implements LookupProvider {
  ServiceResult<List<ImportList>> importLists();
}
