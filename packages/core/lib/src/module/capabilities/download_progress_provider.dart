import '../../models/download_progress.dart';
import '../capability.dart';
import '../service_result.dart';

abstract interface class DownloadProgressProvider implements Capability {
  ServiceResult<List<DownloadProgress>> progress();
}
