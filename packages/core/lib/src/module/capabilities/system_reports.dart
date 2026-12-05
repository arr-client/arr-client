import '../../models/root_folder.dart';
import '../../models/server_task.dart';
import '../../models/system_status.dart';
import '../service_result.dart';
import 'health_provider.dart';

abstract interface class SystemReports implements HealthProvider {
  ServiceResult<SystemStatus> systemStatus();

  ServiceResult<List<RootFolder>> rootFolders();

  ServiceResult<List<ServerTask>> tasks();
}
