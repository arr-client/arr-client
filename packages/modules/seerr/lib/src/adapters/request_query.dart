library;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

enum RequestFilter {
  all(null),
  pending('pending'),
  processing('processing'),
  available('available'),
  failed('failed');

  const RequestFilter(this.wire);

  final String? wire;
}

enum RequestKind {
  all(null),
  movie('movie'),
  series('tv');

  const RequestKind(this.wire);

  final String? wire;
}

enum RequestSort {
  added(null),
  modified('modified');

  const RequestSort(this.wire);

  final String? wire;
}

enum RequestOrder { newest, oldest }

enum RequestOwner { everyone, mine }

@immutable
final class RequestChoices {
  const RequestChoices({
    this.filter,
    this.kind = RequestKind.all,
    this.sort = RequestSort.added,
    this.order = RequestOrder.newest,
    this.owner,
  });

  final RequestFilter? filter;

  final RequestKind kind;

  final RequestSort sort;

  final RequestOrder order;

  final RequestOwner? owner;

  RequestQuery resolve(SessionUser? user) => RequestQuery(
    filter:
        filter ??
        (user != null &&
                user.permissions.contains(ServicePermission.manageRequests)
            ? RequestFilter.pending
            : RequestFilter.all),
    kind: kind,
    sort: sort,
    order: order,
    owner: switch (user) {
      final SessionUser seen
          when seen.permissions.contains(ServicePermission.viewRequests) =>
        owner ?? RequestOwner.everyone,
      _ => RequestOwner.everyone,
    },
  );

  RequestChoices copyWith({
    RequestFilter? filter,
    RequestKind? kind,
    RequestSort? sort,
    RequestOrder? order,
    RequestOwner? owner,
  }) => RequestChoices(
    filter: filter ?? this.filter,
    kind: kind ?? this.kind,
    sort: sort ?? this.sort,
    order: order ?? this.order,
    owner: owner ?? this.owner,
  );

  @override
  bool operator ==(Object other) =>
      other is RequestChoices &&
      other.filter == filter &&
      other.kind == kind &&
      other.sort == sort &&
      other.order == order &&
      other.owner == owner;

  @override
  int get hashCode => Object.hash(filter, kind, sort, order, owner);
}

@immutable
final class RequestQuery {
  const RequestQuery({
    this.filter = RequestFilter.all,
    this.kind = RequestKind.all,
    this.sort = RequestSort.added,
    this.order = RequestOrder.newest,
    this.owner = RequestOwner.everyone,
  });

  final RequestFilter filter;

  final RequestKind kind;

  final RequestSort sort;

  final RequestOrder order;

  final RequestOwner owner;
}
