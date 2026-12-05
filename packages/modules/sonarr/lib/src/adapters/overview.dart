/// Sonarr's calendar, imports and wanted lists. Health and disk space are the
/// shared Servarr ones as they are.
///
/// The state of an episode depends on the download queue, so
/// [SonarrCalendarAdapter.events] and the wanted lists read it too, and fail if
/// that read fails: a queued episode would otherwise be shown as missing. An
/// import has no state, so the two reads of imports leave the queue alone.
library;

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../api/sonarr_api.dart';
import '../models/episode_record.dart';
import '../models/json_fields.dart';
import '../models/media_record.dart';
import '../models/series_record.dart';

const _includeSeries = {
  'includeSeries': ['true'],
};

const _includeEpisodeImages = {
  ..._includeSeries,
  'includeEpisodeImages': ['true'],
};

/// Upcoming episodes and the episodes imported.
final class SonarrCalendarAdapter implements CalendarProvider {
  /// Reads with [_api].
  SonarrCalendarAdapter(this._api);

  final SonarrApi _api;

  /// The monitored episodes airing in the window, each at the instant it airs.
  @override
  ServiceResult<List<CalendarEvent>> events(
    DateTime from,
    DateTime to,
  ) async => switch (await _queued(_api)) {
    // Before the calendar, so that a download that ends between the two reads
    // does not leave its episode missing.
    Ok(:final value) => _calendar(effects: value).events(from, to),
    Err(:final error) => Err(error),
  };

  @override
  ServiceResult<List<ImportedItem>> recentlyAdded() =>
      _calendar().recentlyAdded();

  @override
  ServiceResult<List<ImportedItem>> importedOn(DateTime day) =>
      _calendar().importedOn(day);

  /// The shared calendar. Only its events use [effects].
  ServarrCalendar _calendar({Map<int, QueueEffect> effects = const {}}) =>
      ServarrCalendar(
        _api.shared,
        calendarEvents: (record) => _events(record, effects: effects),
        calendarQuery: _includeEpisodeImages,
        importTitle: _importTitle,
        importImages: _importImages,
        historyQuery: const {
          ..._includeSeries,
          'includeEpisode': ['true'],
        },
      );

  /// A record of `GET calendar`. `airDate`, the day where the network is, is
  /// not used: an episode without an instant is left out.
  List<CalendarEvent> _events(
    JsonObject record, {
    required Map<int, QueueEffect> effects,
  }) {
    final id = requireInt(record, 'id');
    final aired = DateTime.tryParse(optionalText(record, 'airDateUtc') ?? '');
    if (aired == null) return const [];
    return [
      CalendarEvent(
        itemRef: _api.episodeRef(id),
        title: _title(record, record),
        groupTitle: _seriesTitle(record),
        date: aired.toUtc(),
        dateKind: CalendarDateKind.airDate,
        state: episodeState(
          record,
          queue: effects[id] ?? QueueEffect.none,
          now: DateTime.now().toUtc(),
        ),
        images: _episodeImages(record),
      ),
    ];
  }
}

/// Monitored episodes without a file, and below their cutoff, latest aired
/// first. A page is not the library, so nothing is cached.
final class SonarrWantedAdapter implements WantedProvider {
  /// Reads with [_api].
  SonarrWantedAdapter(this._api);

  final SonarrApi _api;

  @override
  ServiceResult<ResultPage<LibraryItem>> missing({int page = 1}) =>
      _read((wanted) => wanted.missing(page: page));

  @override
  ServiceResult<ResultPage<LibraryItem>> cutoffUnmet({int page = 1}) => _read(
    (wanted) => wanted.cutoffUnmet(page: page),
    // These have files; the missing list takes no such parameter.
    query: const {
      'includeEpisodeFile': ['true'],
    },
  );

  ServiceResult<ResultPage<LibraryItem>> _read(
    ServiceResult<ResultPage<LibraryItem>> Function(ServarrWanted wanted)
    list, {
    Map<String, List<String>> query = const {},
  }) async {
    switch (await _queued(_api)) {
      case Err(:final error):
        return Err(error);
      case Ok(value: final effects):
        return list(
          ServarrWanted(
            _api.shared,
            item: (record) => _episode(record, effects: effects),
            query: {
              ..._includeSeries,
              'includeImages': ['true'],
              'sortKey': ['episodes.airDateUtc'],
              'sortDirection': ['descending'],
              ...query,
            },
          ),
        );
    }
  }

  /// A record of `GET wanted/missing` or `GET wanted/cutoff`.
  Episode _episode(
    JsonObject record, {
    required Map<int, QueueEffect> effects,
  }) {
    final id = requireInt(record, 'id');
    return readEpisode(
      record,
      ref: _api.episodeRef(id),
      series: _api.seriesRef(requireInt(record, 'seriesId')),
      seriesTitle: _seriesTitle(record),
      state: episodeState(
        record,
        queue: effects[id] ?? QueueEffect.none,
        now: DateTime.now().toUtc(),
      ),
    );
  }
}

/// What the download queue does to each episode in it.
Future<Result<Map<int, QueueEffect>, ServiceFailure>> _queued(
  SonarrApi api,
) async => switch (await api.queue()) {
  Ok(:final value) => Ok(
    QueueEffect.byId(value, (item) => item.itemRef?.remoteId),
  ),
  // NotFound would say that what was asked for is gone.
  Err(error: NotFound()) => const Err(ServerError(statusCode: 404)),
  Err(:final error) => Err(error),
};

/// The title of a history record: of its episode, or the release's name if the
/// record does not say which series and episode that is.
String _importTitle(JsonObject record) {
  final series = _seriesTitle(record);
  if (record['episode'] case final JsonObject episode
      when series != null &&
          episode['seasonNumber'] is int &&
          episode['episodeNumber'] is int) {
    return _title(record, episode);
  }
  return optionalText(record, 'sourceTitle') ?? '';
}

String? _seriesTitle(JsonObject record) => switch (record['series']) {
  final JsonObject series => optionalText(series, 'title'),
  _ => null,
};

/// The number of an episode, as `S06E01`. For a series of type anime with the
/// absolute number after it, as `S01E13 (#1)`. A daily series is named by the
/// day it aired, as `2026-12-01`, as Sonarr's own screens do.
String _number(JsonObject episode, SeriesType type) {
  String part(String field) => '${requireInt(episode, field)}'.padLeft(2, '0');
  final code = 'S${part('seasonNumber')}E${part('episodeNumber')}';
  switch (type) {
    case SeriesType.daily:
      if (episodeAirDay(episode) case final day?) {
        String two(int number) => '$number'.padLeft(2, '0');
        return '${day.year}-${two(day.month)}-${two(day.day)}';
      }
      return code;
    case SeriesType.anime:
      return switch (optionalPositive(episode, 'absoluteEpisodeNumber')) {
        final absolute? => '$code (#$absolute)',
        null => code,
      };
    case SeriesType.standard || SeriesType.unknown:
      return code;
  }
}

/// What names an episode among those of other series: what is known of the
/// series, its number and its own title. [owner] holds the series, which is
/// the episode's own record where the server embeds it.
String _title(JsonObject owner, JsonObject episode) {
  final type = switch (owner['series']) {
    final JsonObject series => readSeriesType(series['seriesType']),
    _ => SeriesType.standard,
  };
  return [
    ?_seriesTitle(owner),
    _number(episode, type),
    ?optionalText(episode, 'title'),
  ].join(' - ');
}

List<MediaImage> _episodeImages(JsonObject record) => [
  ...readImages(record['images']),
  ...embeddedSeriesImages(record['series']),
];

List<MediaImage> _importImages(JsonObject record) => [
  if (record['episode'] case final JsonObject episode)
    ...readImages(episode['images']),
  ...embeddedSeriesImages(record['series']),
];
