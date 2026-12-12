library;

import 'availability.dart';
import 'discovery_media_type.dart';
import 'discovery_title.dart';
import 'request_status.dart';
import 'service_permission.dart';

enum RequestBlock { notPermitted, blocklisted, available, requested }

enum RequestPlan { approvedAtOnce, waiting }

extension RequestRules on DiscoveryTitle {
  RequestBlock? requestBlock(
    Set<ServicePermission> permissions, {
    required bool is4k,
  }) {
    final availability = is4k ? availability4k : this.availability;
    final status = is4k ? requestStatus4k : requestStatus;
    final isMovie = mediaType == DiscoveryMediaType.movie;
    if (availability.blocksRequest) return RequestBlock.blocklisted;
    if (isMovie &&
        (availability == Availability.available ||
            availability == Availability.partial)) {
      return RequestBlock.available;
    }
    if (isMovie &&
        (availability == Availability.pending ||
            availability == Availability.processing ||
            status == RequestStatus.pending ||
            status == RequestStatus.approved ||
            status == RequestStatus.failed)) {
      return RequestBlock.requested;
    }
    return permissions.contains(_permission(is4k: is4k))
        ? null
        : RequestBlock.notPermitted;
  }

  RequestPlan requestPlan(
    Set<ServicePermission> permissions, {
    required bool is4k,
  }) => permissions.contains(_autoApproval(is4k: is4k))
      ? RequestPlan.approvedAtOnce
      : RequestPlan.waiting;

  bool shows4k(Set<ServicePermission> permissions) =>
      availability4k != Availability.unknown ||
      requestStatus4k != null ||
      permissions.contains(_permission(is4k: true));

  ServicePermission _permission({required bool is4k}) =>
      switch ((mediaType, is4k)) {
        (DiscoveryMediaType.movie, false) => ServicePermission.requestMovies,
        (DiscoveryMediaType.movie, true) => ServicePermission.request4kMovies,
        (DiscoveryMediaType.series, false) => ServicePermission.requestSeries,
        (DiscoveryMediaType.series, true) => ServicePermission.request4kSeries,
      };

  ServicePermission _autoApproval({required bool is4k}) => switch ((
    mediaType,
    is4k,
  )) {
    (DiscoveryMediaType.movie, false) => ServicePermission.autoApproveMovies,
    (DiscoveryMediaType.movie, true) => ServicePermission.autoApprove4kMovies,
    (DiscoveryMediaType.series, false) => ServicePermission.autoApproveSeries,
    (DiscoveryMediaType.series, true) => ServicePermission.autoApprove4kSeries,
  };
}
