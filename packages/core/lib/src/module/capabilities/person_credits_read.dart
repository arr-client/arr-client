import '../../models/discovery_title.dart';
import '../service_result.dart';

abstract interface class PersonCreditsRead {
  ServiceResult<List<DiscoveryTitle>> creditsOf(int personId);
}
