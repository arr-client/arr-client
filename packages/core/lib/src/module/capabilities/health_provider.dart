import '../../models/disk_space.dart';
import '../../models/health_issue.dart';
import '../capability.dart';
import '../service_result.dart';

abstract interface class HealthProvider implements Capability {
  bool get providesDiskSpace;

  ServiceResult<List<HealthIssue>> health();

  ServiceResult<List<DiskSpace>> diskSpace();
}

abstract interface class WithoutHealthAlerts implements Capability {}
