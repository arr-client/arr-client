library;

import 'package:core/core.dart';

import '../api/seerr_api.dart';
import 'records.dart';
import 'server.dart';

final class SeasonChoice {
  const SeasonChoice({
    required this.number,
    required this.availability,
    required this.requested,
    this.episodeCount,
    this.inAll = true,
  });

  final int number;

  final int? episodeCount;

  final Availability availability;

  final bool requested;

  final bool inAll;

  bool get isOpen =>
      !requested &&
      (availability == Availability.unknown ||
          availability == Availability.deleted);
}

final class SeasonChoices {
  const SeasonChoices({required this.seasons, required this.mayChoose});

  final List<SeasonChoice> seasons;

  final bool mayChoose;
}

final class SeerrSeasonAdapter {
  SeerrSeasonAdapter(InstanceContext context)
    : _api = SeerrApi(context),
      _server = SeerrServer.of(context.instance.lastProbe);

  final SeerrApi _api;
  final SeerrServer _server;

  ServiceResult<SeasonChoices> seasons(int tmdbId, {required bool is4k}) async {
    final Map<String, Object?> settings;
    switch (await _api.readObject('settings/public')) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        settings = value;
    }
    final mayChoose = settings['partialRequestsEnabled'] != false;
    final specials = settings['enableSpecialEpisodes'];
    return readRecord(
      _api,
      'tv/$tmdbId',
      (series) => _choices(
        series,
        is4k: is4k,
        specials: specials is bool ? specials : mayChoose,
        specialsInAll: specials == true,
        mayChoose: mayChoose,
      ),
    );
  }

  SeasonChoices _choices(
    JsonObject series, {
    required bool is4k,
    required bool specials,
    required bool specialsInAll,
    required bool mayChoose,
  }) {
    final media = switch (series['mediaInfo']) {
      null => null,
      final info => asObject(info),
    };
    final requested = <int>{
      for (final request in _objects(media?['requests']))
        if ((request['is4k'] == true) == is4k &&
            request['status'] != 3 &&
            request['status'] != 5)
          for (final season in _objects(request['seasons']))
            requireInt(season, 'seasonNumber'),
    };
    final states = {
      for (final season in _objects(media?['seasons']))
        requireInt(season, 'seasonNumber'): _server.availability(
          season[is4k ? 'status4k' : 'status'],
        ),
    };
    return SeasonChoices(
      mayChoose: mayChoose,
      seasons: [
        for (final season in asObjects(series['seasons']))
          if (requireInt(season, 'seasonNumber') case final number
              when (number > 0 || specials) && season['episodeCount'] != 0)
            SeasonChoice(
              number: number,
              episodeCount: switch (season['episodeCount']) {
                final int count => count,
                _ => null,
              },
              availability: states[number] ?? Availability.unknown,
              requested: requested.contains(number),
              inAll: number > 0 || specialsInAll,
            ),
      ],
    );
  }

  static List<JsonObject> _objects(Object? value) =>
      value == null ? const [] : asObjects(value);
}
