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

final class SonarrCalendarAdapter implements CalendarProvider {
  SonarrCalendarAdapter(this._api);

  final SonarrApi _api;

  @override
  ServiceResult<List<CalendarEvent>> events(DateTime from, DateTime to) async =>
      switch (await _queued(_api)) {
        Ok(:final value) => _calendar(effects: value).events(from, to),
        Err(:final error) => Err(error),
      };

  @override
  ServiceResult<List<ImportedItem>> recentlyAdded() =>
      _calendar().recentlyAdded();

  @override
  ServiceResult<List<ImportedItem>> importedOn(DateTime day) =>
      _calendar().importedOn(day);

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

final class SonarrWantedAdapter implements WantedProvider {
  SonarrWantedAdapter(this._api);

  final SonarrApi _api;

  @override
  ServiceResult<ResultPage<LibraryItem>> missing({int page = 1}) =>
      _read((wanted) => wanted.missing(page: page));

  @override
  ServiceResult<ResultPage<LibraryItem>> cutoffUnmet({int page = 1}) => _read(
    (wanted) => wanted.cutoffUnmet(page: page),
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

Future<Result<Map<int, QueueEffect>, ServiceFailure>> _queued(
  SonarrApi api,
) async => switch (await api.queue()) {
  Ok(:final value) => Ok(
    QueueEffect.byId(value, (item) => item.itemRef?.remoteId),
  ),
  Err(error: NotFound()) => const Err(ServerError(statusCode: 404)),
  Err(:final error) => Err(error),
};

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
