import 'package:core/core.dart';

import '../adapters/destinations.dart';
import '../adapters/discovery.dart';
import '../adapters/requests.dart';
import '../adapters/seasons.dart';
import 'title_watch.dart';

final class SeerrSource implements WatchHost {
  SeerrSource({
    required this.instanceId,
    required this.discovery,
    required this.titles,
    required this.requests,
    required this.seasons,
    required this.destinations,
    required this.artwork,
    required this.logger,
    this.layout,
    this.saved,
    this.followed,
    this.watchRegion,
  });

  final String instanceId;

  final DiscoveryProvider discovery;

  final SeerrDiscoveryAdapter titles;

  final SeerrRequestAdapter requests;

  final SeerrSeasonAdapter seasons;

  final SeerrDestinationAdapter destinations;

  @override
  final ArtworkLoader artwork;

  final Logger logger;

  final DiscoverLayoutScope? layout;

  final SavedTitlesScope? saved;

  final FollowedPeopleScope? followed;

  @override
  final WatchRegionScope? watchRegion;

  ServiceResult<T> guard<T>(
    ServiceResult<T> Function() read, {
    ServiceFailure otherwise = const MalformedResponse(),
  }) async {
    try {
      return await read();
    } catch (error) {
      logger.log(
        LogLevel.error,
        'A request service call failed (${error.runtimeType})',
      );
      return Err(otherwise);
    }
  }
}
