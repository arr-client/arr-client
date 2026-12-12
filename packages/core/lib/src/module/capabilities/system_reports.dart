import '../../models/root_folder.dart';
import '../../models/scheduled_task.dart';
import '../../models/server_log_entry.dart';
import '../../models/server_task.dart';
import '../../models/server_update.dart';
import '../../models/system_status.dart';
import '../service_result.dart';
import 'health_provider.dart';

abstract interface class SystemReports implements HealthProvider {
  bool get providesRootFolders;

  bool get providesTasks;

  bool get providesUpdates;

  ServiceResult<SystemStatus> systemStatus();

  ServiceResult<List<RootFolder>> rootFolders();

  ServiceResult<List<ServerTask>> tasks();

  ServiceResult<List<ScheduledTask>> scheduledTasks();

  ServiceResult<List<ServerUpdate>> updates();

  ServiceResult<ServerLogPage> events({
    ServerLogLevel? atLeast,
    int page = 1,
    int pageSize = 50,
  });
}
