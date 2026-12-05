import '../../models/media_target.dart';
import '../../models/release.dart';
import '../capability.dart';
import '../service_result.dart';

abstract interface class ReleaseProvider implements Capability {
  ServiceResult<List<Release>> releases(MediaTarget target);

  ServiceResult<void> grab(Release release);
}
