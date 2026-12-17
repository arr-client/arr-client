library;

import 'package:core/core.dart';

import '../api/permissions.dart';
import 'extras.dart';
import 'facts.dart';
import 'records.dart';
import 'server.dart';

enum SeasonState {
  available,
  partial,
  processing,
  waiting,
  failed,
  blocklisted,
  removed,
  notRequested,
}

typedef Viewer = ({int id, int bits});

final class TitleRequest {
  const TitleRequest({
    required this.id,
    required this.status,
    required this.is4k,
    required this.requestedBy,
    required this.own,
    this.createdAt,
    this.seasons = const [],
  });

  final int id;

  final RequestStatus status;

  final bool is4k;

  final ServiceUser requestedBy;

  final bool own;

  final DateTime? createdAt;

  final List<int> seasons;

  bool get mayOpen => own && status == RequestStatus.pending;
}

final class SeasonVariant {
  const SeasonVariant({required this.state, this.requesters = const []});

  final SeasonState state;

  final List<String> requesters;
}

final class SeasonStanding {
  const SeasonStanding({
    required this.number,
    required this.standard,
    required this.fourK,
    this.episodeCount,
  });

  final int number;

  final int? episodeCount;

  final SeasonVariant standard;

  final SeasonVariant fourK;

  SeasonVariant variant({required bool is4k}) => is4k ? fourK : standard;
}

final class TitleStanding {
  const TitleStanding({
    this.seasons = const [],
    this.requests = const [],
    this.viewerKnown = false,
    this.seesEveryone = false,
  });

  final List<SeasonStanding> seasons;

  final List<TitleRequest> requests;

  final bool viewerKnown;

  final bool seesEveryone;

  List<TitleRequest> requestsOf({required bool is4k}) => [
    for (final request in requests)
      if (request.is4k == is4k) request,
  ];
}

final class TitleDetail {
  const TitleDetail({
    required this.title,
    required this.standing,
    this.extras = const TitleExtras(),
    this.facts = const TitleFacts(),
  });

  final DiscoveryTitle title;

  final TitleStanding standing;

  final TitleExtras extras;

  final TitleFacts facts;
}

typedef _Raw = ({
  int id,
  RequestStatus status,
  bool is4k,
  ServiceUser requestedBy,
  DateTime? createdAt,
  List<int> seasons,
});

TitleStanding titleStanding(
  JsonObject object,
  DiscoveryMediaType type, {
  required SeerrServer server,
  required Viewer? viewer,
}) {
  final media = switch (object['mediaInfo']) {
    null => null,
    final info => asObject(info),
  };
  final all = [
    for (final request in _objects(media?['requests'])) _raw(request),
  ]..sort((a, b) => b.id.compareTo(a.id));
  final everyone = viewer != null && seesEveryRequest(viewer.bits);
  final visible = [
    if (viewer != null)
      for (final request in all)
        if (everyone || request.requestedBy.id == viewer.id) request,
  ];
  final states = {
    for (final season in _objects(media?['seasons']))
      requireInt(season, 'seasonNumber'): season,
  };
  return TitleStanding(
    viewerKnown: viewer != null,
    seesEveryone: everyone,
    requests: [
      for (final request in visible)
        TitleRequest(
          id: request.id,
          status: request.status,
          is4k: request.is4k,
          requestedBy: request.requestedBy,
          own: request.requestedBy.id == viewer?.id,
          createdAt: request.createdAt,
          seasons: request.seasons,
        ),
    ],
    seasons: type == DiscoveryMediaType.series
        ? [
            for (final season in _objects(object['seasons']))
              if (season['episodeCount'] != 0)
                _season(
                  season,
                  states: states,
                  all: all,
                  visible: visible,
                  server: server,
                ),
          ]
        : const [],
  );
}

_Raw _raw(JsonObject request) {
  final by = request['requestedBy'];
  final created = request['createdAt'];
  return (
    id: requireInt(request, 'id'),
    status: requestStatusOf(request['status']),
    is4k: request['is4k'] == true,
    requestedBy: by == null
        ? const ServiceUser(id: -1, name: '')
        : serviceUser(by),
    createdAt: created is String ? DateTime.tryParse(created) : null,
    seasons: [
      for (final season in _objects(request['seasons']))
        requireInt(season, 'seasonNumber'),
    ],
  );
}

SeasonStanding _season(
  JsonObject season, {
  required Map<int, JsonObject> states,
  required List<_Raw> all,
  required List<_Raw> visible,
  required SeerrServer server,
}) {
  final number = requireInt(season, 'seasonNumber');
  final count = season['episodeCount'];
  SeasonVariant variant({required bool is4k}) {
    final availability = server.availability(
      states[number]?[is4k ? 'status4k' : 'status'],
    );
    bool covers(_Raw request) =>
        request.is4k == is4k && request.seasons.contains(number);
    final covering = [
      for (final request in all)
        if (covers(request)) request,
    ];
    final active = [
      for (final request in covering)
        if (request.status == RequestStatus.pending ||
            request.status == RequestStatus.approved ||
            request.status == RequestStatus.failed)
          request,
    ];
    return SeasonVariant(
      state: switch (availability) {
        Availability.available => SeasonState.available,
        Availability.partial => SeasonState.partial,
        Availability.processing => SeasonState.processing,
        Availability.pending => SeasonState.waiting,
        Availability.blocklisted => SeasonState.blocklisted,
        Availability.unknown || Availability.deleted =>
          active.isNotEmpty
              ? switch (active.first.status) {
                  RequestStatus.approved => SeasonState.processing,
                  RequestStatus.failed => SeasonState.failed,
                  _ => SeasonState.waiting,
                }
              : availability == Availability.deleted
              ? SeasonState.removed
              : SeasonState.notRequested,
      },
      requesters: {
        for (final request in visible)
          if (covers(request) && request.status != RequestStatus.declined)
            ?_nameOf(request.requestedBy),
      }.toList(),
    );
  }

  return SeasonStanding(
    number: number,
    episodeCount: count is int ? count : null,
    standard: variant(is4k: false),
    fourK: variant(is4k: true),
  );
}

String? _nameOf(ServiceUser user) =>
    user.name.trim().isEmpty ? null : user.name.trim();

List<JsonObject> _objects(Object? value) =>
    value == null ? const [] : asObjects(value);
