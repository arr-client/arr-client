library;

import 'package:core/core.dart';

RequestBlock? requestBlock(
  DiscoveryTitle title,
  SessionUser user, {
  required bool is4k,
}) => title.requestBlock(user.permissions, is4k: is4k);

bool shows4k(DiscoveryTitle title, SessionUser? user) =>
    title.shows4k(user?.permissions ?? const {});

enum ArrivalOwner { own, unknown }

typedef Arrival = ({ArrivalOwner owner, RequestStatus status});

Arrival? arrivalOf(
  DiscoveryTitle title, {
  required bool is4k,
  required Set<int>? before,
  required int? userId,
}) {
  if (before == null) return null;
  final fresh = [
    for (final request in title.requests)
      if (request.is4k == is4k && !before.contains(request.id)) request,
  ]..sort((a, b) => b.id.compareTo(a.id));
  for (final request in fresh) {
    if (userId != null && request.requestedById == userId) {
      return (owner: ArrivalOwner.own, status: request.status);
    }
  }
  for (final request in fresh) {
    if (request.requestedById == null) {
      return (owner: ArrivalOwner.unknown, status: request.status);
    }
  }
  return null;
}
