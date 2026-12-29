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
    this.airDate,
    this.inAll = true,
  });

  final int number;

  final DateTime? airDate;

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

final class SeasonEpisode {
  const SeasonEpisode({
    required this.number,
    this.name,
    this.airDate,
    this.overview,
  });

  final int number;

  final String? name;

  final DateTime? airDate;

  final String? overview;
}

final class SeasonEpisodes {
  const SeasonEpisodes({required this.number, required this.episodes});

  final int number;

  final List<SeasonEpisode> episodes;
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

  ServiceResult<SeasonEpisodes> episodes(int tmdbId, int number) => readRecord(
    _api,
    'tv/$tmdbId/season/$number',
    (season) => SeasonEpisodes(
      number: number,
      episodes: [
        for (final episode in _objects(season['episodes']))
          SeasonEpisode(
            number: requireInt(episode, 'episodeNumber'),
            name: _text(episode['name']),
            airDate: switch (episode['airDate']) {
              final String date => DateTime.tryParse(date),
              _ => null,
            },
            overview: _text(episode['overview']),
          ),
      ],
    ),
  );

  static DateTime? _airDate(Object? value) {
    if (value is! String || value.length < 10) return null;
    final day = value.substring(0, 10);
    final parsed = DateTime.tryParse(day);
    return parsed != null && parsed.toIso8601String().startsWith(day)
        ? parsed
        : null;
  }

  static String? _text(Object? value) => switch (value) {
    final String text when text.trim().isNotEmpty => text.trim(),
    _ => null,
  };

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
              airDate: _airDate(season['airDate']),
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
