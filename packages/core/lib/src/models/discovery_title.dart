import 'availability.dart';
import 'discovery_media_type.dart';
import 'media_image.dart';
import 'request_status.dart';

final class DiscoveryTitle {
  const DiscoveryTitle({
    required this.tmdbId,
    required this.mediaType,
    required this.title,
    required this.availability,
    required this.availability4k,
    this.mediaId,
    this.tvdbId,
    this.year,
    this.poster,
    this.requestStatus,
    this.requestStatus4k,
    this.hasActiveRequest = false,
  });

  final int tmdbId;

  final int? mediaId;

  final DiscoveryMediaType mediaType;

  final String title;

  final int? tvdbId;

  final int? year;

  final MediaImage? poster;

  final Availability availability;

  final Availability availability4k;

  final RequestStatus? requestStatus;

  final RequestStatus? requestStatus4k;

  final bool hasActiveRequest;
}
