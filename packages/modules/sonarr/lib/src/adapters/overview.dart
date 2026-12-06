library;

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../api/sonarr_api.dart';
import '../models/episode_record.dart';
import '../models/episode_slot_record.dart';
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

const _calendarQuery = {
  ..._includeEpisodeImages,
  'includeEpisodeFile': ['true'],
};

final class SonarrCalendarAdapter implements CalendarProvider {
  SonarrCalendarAdapter(this._api);

  final SonarrApi _api;

  @override
  ServiceResult<List<CalendarEvent>> events(
    DateTime from,
    DateTime to, {
    bool unmonitored = false,
  }) async => switch (await _queued(_api)) {
    Ok(:final value) => _calendar(
      effects: value,
    ).events(from, to, unmonitored: unmonitored),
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
        calendarQuery: _calendarQuery,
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
        slot: readEpisodeSlot(record, queue: effects[id] ?? QueueEffect.none),
      ),
    ];
  }
}

final class SonarrWantedAdapter implements WantedControls {
  SonarrWantedAdapter(this._api);

  final SonarrApi _api;

  @override
  final sorts = const [
    WantedSort.title,
    WantedSort.airDate,
    WantedSort.lastSearch,
  ];

  @override
  Set<MediaKind> get monitorable => const {MediaKind.episode};

  @override
  ServiceResult<ResultPage<LibraryItem>> missing({int page = 1}) =>
      missingBy(const WantedQuery(), page: page);

  @override
  ServiceResult<ResultPage<LibraryItem>> cutoffUnmet({int page = 1}) =>
      cutoffUnmetBy(const WantedQuery(), page: page);

  @override
  ServiceResult<ResultPage<LibraryItem>> missingBy(
    WantedQuery query, {
    int page = 1,
  }) =>
      _read(query, (wanted, extra) => wanted.missing(page: page, query: extra));

  @override
  ServiceResult<ResultPage<LibraryItem>> cutoffUnmetBy(
    WantedQuery query, {
    int page = 1,
  }) => _read(
    query,
    (wanted, extra) => wanted.cutoffUnmet(
      page: page,
      query: {
        ...extra,
        'includeEpisodeFile': ['true'],
      },
    ),
    cutoffs: true,
  );

  @override
  ServiceResult<void> setMonitored(List<ItemRef> items, bool monitored) {
    if (items.isEmpty) throw ArgumentError.value(items, 'items', 'is empty');
    for (final ref in items) {
      if (ref.instanceId != _api.instanceId || ref.kind != MediaKind.episode) {
        throw ArgumentError.value(ref, 'items', 'not an episode of this one');
      }
    }
    return _api.monitorEpisodes([
      for (final ref in items) ref.remoteId,
    ], monitored: monitored);
  }

  ServiceResult<ResultPage<LibraryItem>> _read(
    WantedQuery query,
    ServiceResult<ResultPage<LibraryItem>> Function(
      ServarrWanted wanted,
      Map<String, List<String>> query,
    )
    list, {
    bool cutoffs = false,
  }) async {
    final order = sorts.contains(query.sort) ? query : const WantedQuery();
    switch (await _queued(_api)) {
      case Err(:final error):
        return Err(error);
      case Ok(value: final effects):
        final names = cutoffs ? await _cutoffNames() : const <int, String>{};
        return list(
          ServarrWanted(
            _api.shared,
            item: (record) =>
                _episode(record, effects: effects, cutoffs: names),
            query: {
              ..._includeSeries,
              'includeImages': ['true'],
            },
          ),
          {
            'sortKey': [_sortKey(order.sort)],
            'sortDirection': [order.ascending ? 'ascending' : 'descending'],
            'monitored': ['${query.monitored}'],
          },
        );
    }
  }

  Future<Map<int, String>> _cutoffNames() async =>
      switch (await _api.shared.read('qualityprofile', _readCutoffs)) {
        Ok(:final value) => value,
        Err() => const {},
      };

  Episode _episode(
    JsonObject record, {
    required Map<int, QueueEffect> effects,
    required Map<int, String> cutoffs,
  }) {
    final id = requireInt(record, 'id');
    final profile = switch (record['series']) {
      final JsonObject series => optionalPositive(series, 'qualityProfileId'),
      _ => null,
    };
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
      qualityCutoff: profile == null ? null : cutoffs[profile],
    );
  }
}

String _sortKey(WantedSort sort) => switch (sort) {
  WantedSort.title => 'series.sortTitle',
  WantedSort.lastSearch => 'episodes.lastSearchTime',
  _ => 'episodes.airDateUtc',
};

Map<int, String> _readCutoffs(Object? json) {
  String? name(JsonObject item, int cutoff) {
    final quality = item['quality'];
    if (quality is JsonObject && quality['id'] == cutoff) {
      return optionalText(quality, 'name');
    }
    if (quality == null && item['id'] == cutoff) {
      return optionalText(item, 'name');
    }
    return null;
  }

  final cutoffs = <int, String>{};
  for (final profile in asObjects(json)) {
    final id = profile['id'];
    final cutoff = profile['cutoff'];
    if (id is! int || cutoff is! int) continue;
    final items = profile['items'];
    for (final item
        in items is List<Object?> ? asObjects(items) : <JsonObject>[]) {
      if (name(item, cutoff) case final found?) {
        cutoffs[id] = found;
        break;
      }
    }
  }
  return cutoffs;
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
