/// Whether a variant of a title is offered for request (spec story 9). Every
/// screen that offers a request asks here, so that they agree.
library;

import 'availability.dart';
import 'discovery_media_type.dart';
import 'discovery_title.dart';
import 'request_status.dart';
import 'service_permission.dart';

/// Why a variant is not offered for request.
enum RequestBlock {
  /// The user may not request it.
  notPermitted,

  /// The server blocks it.
  blocklisted,

  /// It is there already.
  available,

  /// It has been asked for already.
  requested,
}

/// The rules of requesting a title.
extension RequestRules on DiscoveryTitle {
  /// Why the chosen variant is not offered to an identity with [permissions],
  /// or null if it is.
  ///
  /// A series that is there or asked for, in part or as a whole, stays on
  /// offer: it can gain seasons, and which can be requested is known with the
  /// seasons.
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
    // The server takes one request for a movie until it is declined or done.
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

  /// Whether anything is to be said about the 4K variant: most servers have
  /// none.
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
}
