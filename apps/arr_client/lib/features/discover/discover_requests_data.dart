library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../calendar/today.dart';
import 'discover_rails_data.dart';

const discoverRequestTitleReads = 4;

enum RequestStanding {
  ready,
  partly,
  waiting,
  beingAdded,
  declined,
  failed,
  removed,
  blocklisted,
}

RequestStanding? requestStandingOf(MediaRequest request) {
  final status = request.status;
  final availability = request.availability;
  if (status == RequestStatus.declined) return RequestStanding.declined;
  if (status == RequestStatus.failed) return RequestStanding.failed;
  if (availability == Availability.deleted) return RequestStanding.removed;
  if (availability == Availability.blocklisted) {
    return RequestStanding.blocklisted;
  }
  return switch (status) {
    RequestStatus.pending => RequestStanding.waiting,
    RequestStatus.approved => switch (availability) {
      Availability.available => RequestStanding.ready,
      Availability.partial => RequestStanding.partly,
      _ => RequestStanding.beingAdded,
    },
    RequestStatus.completed => switch (availability) {
      Availability.available => RequestStanding.ready,
      Availability.partial => RequestStanding.partly,
      _ => null,
    },
    _ => switch (availability) {
      Availability.available => RequestStanding.ready,
      Availability.partial => RequestStanding.partly,
      Availability.processing => RequestStanding.beingAdded,
      Availability.pending => RequestStanding.waiting,
      _ => null,
    },
  };
}

bool isReadyRequest(MediaRequest request) =>
    requestStandingOf(request) == RequestStanding.ready;

int _newestFirst(MediaRequest a, MediaRequest b) {
  final left = a.createdAt;
  final right = b.createdAt;
  if (left != null && right != null) {
    final byDate = right.compareTo(left);
    if (byDate != 0) return byDate;
  } else if (left != null) {
    return -1;
  } else if (right != null) {
    return 1;
  }
  return b.id.compareTo(a.id);
}

List<MediaRequest> yourRequests(
  List<MediaRequest> requests, {
  int limit = discoverRailLimit,
}) {
  final newest = [...requests]..sort(_newestFirst);
  final seen = <DiscoveryRef>{};
  final kept = <MediaRequest>[
    for (final request in newest)
      if (seen.add(request.titleRef)) request,
  ].take(limit).toList();
  return [
    ...kept.where(isReadyRequest),
    ...kept.where((request) => !isReadyRequest(request)),
  ];
}

final class DiscoverRequests {
  const DiscoverRequests({
    this.requests,
    this.titles = const {},
    this.readAt,
    this.reading = false,
    this.failure,
  });

  final List<MediaRequest>? requests;

  final Map<DiscoveryRef, DiscoveryTitle> titles;

  final DateTime? readAt;

  final bool reading;

  final ServiceFailure? failure;

  DiscoverRequests loading() => DiscoverRequests(
    requests: requests,
    titles: titles,
    readAt: readAt,
    reading: true,
  );

  DiscoverRequests failed(ServiceFailure failure) => DiscoverRequests(
    requests: requests,
    titles: titles,
    readAt: readAt,
    failure: failure,
  );

  DiscoverRequests named(Map<DiscoveryRef, DiscoveryTitle> titles) =>
      DiscoverRequests(
        requests: requests,
        titles: titles,
        readAt: readAt,
        reading: reading,
        failure: failure,
      );

  DateTime? staleSince(DateTime now) {
    final at = readAt;
    if (requests == null || at == null) return null;
    if (failure != null || now.difference(at) > discoverRailStale) return at;
    return null;
  }
}

final discoverRequestsProvider =
    NotifierProvider.family<DiscoverRequestsNotifier, DiscoverRequests, String>(
      DiscoverRequestsNotifier.new,
    );

class DiscoverRequestsNotifier extends Notifier<DiscoverRequests> {
  DiscoverRequestsNotifier(this.instanceId);

  final String instanceId;

  var _round = 0;

  final _titles = <DiscoveryRef, DiscoveryTitle>{};

  @override
  DiscoverRequests build() {
    ref.listen(discoverReloadProvider, (_, _) => unawaited(reload()));
    Future.microtask(reload);
    return const DiscoverRequests(reading: true);
  }

  Future<void> reload() async {
    if (!ref.mounted) return;
    final round = ++_round;
    state = state.loading();
    final instance = ref.read(scopeProvider)?.instance(instanceId);
    final requests = instance?.capability(CapabilityKind.request);
    if (requests == null) {
      state = state.failed(const NotFound());
      return;
    }
    Result<ResultPage<MediaRequest>, ServiceFailure> answer;
    try {
      answer = await requests.list(ownOnly: true);
    } on Object {
      answer = const Err(MalformedResponse());
    }
    if (!ref.mounted || round != _round) return;
    switch (answer) {
      case Ok(:final value):
        final shown = yourRequests(value.items);
        state = DiscoverRequests(
          requests: shown,
          titles: Map.unmodifiable(_titles),
          readAt: ref.read(clockProvider)(),
        );
        await _readTitles(shown);
      case Err(:final error):
        state = state.failed(error);
    }
  }

  Future<void> _readTitles(List<MediaRequest> shown) async {
    final discovery = ref
        .read(scopeProvider)
        ?.instance(instanceId)
        ?.capability(CapabilityKind.discovery);
    if (discovery == null) return;
    final waiting = [
      for (final request in shown)
        if (!_titles.containsKey(request.titleRef)) request.titleRef,
    ];
    Future<void> worker() async {
      while (waiting.isNotEmpty && ref.mounted) {
        final wanted = waiting.removeAt(0);
        Result<DiscoveryTitle, ServiceFailure> found;
        try {
          found = await discovery.detail(wanted);
        } on Object {
          found = const Err(MalformedResponse());
        }
        if (!ref.mounted) return;
        if (found case Ok(:final value)) {
          _titles[wanted] = value;
          state = state.named(Map.unmodifiable(_titles));
        }
      }
    }

    await Future.wait([
      for (var n = 0; n < discoverRequestTitleReads; n++) worker(),
    ]);
  }
}
