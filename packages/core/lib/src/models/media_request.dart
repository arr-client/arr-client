import 'availability.dart';
import 'discovery_ref.dart';
import 'request_status.dart';
import 'service_permission.dart';
import 'service_user.dart';
import 'session_user.dart';

final class RequestFetch {
  const RequestFetch({this.fraction, this.timeLeft, this.status});

  final double? fraction;

  final Duration? timeLeft;

  final String? status;
}

final class MediaRequest {
  const MediaRequest({
    required this.id,
    required this.titleRef,
    required this.requestedBy,
    required this.status,
    required this.availability,
    required this.is4k,
    this.seasons = const [],
    this.createdAt,
    this.updatedAt,
    this.decidedBy,
    this.fetches = const [],
  });

  final int id;

  final DiscoveryRef titleRef;

  final ServiceUser requestedBy;

  final RequestStatus status;

  final Availability availability;

  final List<int> seasons;

  final bool is4k;

  final DateTime? createdAt;

  final DateTime? updatedAt;

  final ServiceUser? decidedBy;

  final List<RequestFetch> fetches;

  bool canBeDeletedBy(SessionUser user) =>
      user.permissions.contains(ServicePermission.manageRequests) ||
      (requestedBy.id == user.id && status == RequestStatus.pending);
}
