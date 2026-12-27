import '../../models/discovery_media_type.dart';
import '../../models/discovery_title.dart';
import '../../models/result_page.dart';
import '../service_result.dart';

enum DiscoveryOrder { topRated, justReleased }

const rankedMinimumVotes = 200;

const justReleasedDays = 14;

abstract interface class RankedDiscovery {
  bool get ranksTitles;

  ServiceResult<ResultPage<DiscoveryTitle>> ranked(
    DiscoveryMediaType mediaType,
    DiscoveryOrder order, {
    required DateTime today,
    int page = 1,
  });
}
