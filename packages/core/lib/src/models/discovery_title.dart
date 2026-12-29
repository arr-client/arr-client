import 'availability.dart';
import 'discovery_media_type.dart';
import 'media_image.dart';
import 'request_status.dart';

final class ExistingRequest {
  const ExistingRequest({
    required this.id,
    required this.status,
    required this.is4k,
    this.requestedById,
  });

  final int id;

  final RequestStatus status;

  final bool is4k;

  final int? requestedById;
}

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
    this.releaseDate,
    this.rating,
    this.overview,
    this.genreIds = const [],
    this.poster,
    this.backdrop,
    this.requestStatus,
    this.requestStatus4k,
    this.hasActiveRequest = false,
    this.requests = const [],
  });

  final int tmdbId;

  final int? mediaId;

  final DiscoveryMediaType mediaType;

  final String title;

  final int? tvdbId;

  final int? year;

  final DateTime? releaseDate;

  final double? rating;

  final String? overview;

  final List<int> genreIds;

  final MediaImage? poster;

  final MediaImage? backdrop;

  final Availability availability;

  final Availability availability4k;

  final RequestStatus? requestStatus;

  final RequestStatus? requestStatus4k;

  final bool hasActiveRequest;

  final List<ExistingRequest> requests;
}
