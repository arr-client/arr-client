import '../../models/release.dart';
import '../service_result.dart';
import 'release_provider.dart';

final class ReleaseMatch {
  const ReleaseMatch({required this.seriesId, required this.episodeIds});

  final int seriesId;

  final List<int> episodeIds;
}

abstract interface class ReleaseControls implements ReleaseProvider {
  ServiceResult<void> grabAs(Release release, ReleaseMatch match);
}
