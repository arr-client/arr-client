import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../api/radarr_api.dart';
import '../models/image_record.dart';
import '../models/json_fields.dart';
import '../models/movie_record.dart';
import 'queued_movies.dart';

const _releaseFields = [
  ('inCinemas', CalendarDateKind.inCinemas),
  ('digitalRelease', CalendarDateKind.digitalRelease),
  ('physicalRelease', CalendarDateKind.physicalRelease),
];

final class RadarrCalendarAdapter implements CalendarProvider {
  RadarrCalendarAdapter(this._api, this._instanceId);

  final RadarrApi _api;
  final String _instanceId;

  @override
  ServiceResult<List<CalendarEvent>> events(
    DateTime from,
    DateTime to, {
    bool unmonitored = false,
  }) async => switch (await queuedMovies(_api)) {
    Ok(:final value) => await _calendar(
      queued: value,
    ).events(from, to, unmonitored: unmonitored),
    Err(:final error) => Err(error),
  };

  @override
  ServiceResult<List<ImportedItem>> recentlyAdded() =>
      _calendar().recentlyAdded();

  @override
  ServiceResult<List<ImportedItem>> importedOn(DateTime day) =>
      _calendar().importedOn(day);

  ServarrCalendar _calendar({Map<int, QueueEffect> queued = const {}}) =>
      ServarrCalendar(
        _api.shared,
        calendarEvents: (record) => _releases(record, queued),
        calendarQuery: const {},
        importTitle: _importTitle,
        importImages: _importImages,
        historyQuery: const {
          'includeMovie': ['true'],
        },
      );

  List<CalendarEvent> _releases(
    JsonObject record,
    Map<int, QueueEffect> queued,
  ) {
    final id = requireInt(record, 'id');
    final ref = ItemRef(
      instanceId: _instanceId,
      kind: MediaKind.movie,
      remoteId: id,
    );
    final title = requireText(record, 'title');
    final state = movieState(record, queue: queued[id] ?? QueueEffect.none);
    final images = readImages(record);
    final tagIds = switch (record['tags']) {
      final List<Object?> tags => tags.whereType<int>().toSet(),
      _ => const <int>{},
    };
    return [
      for (final (field, kind) in _releaseFields)
        if (_day(record, field) case final date?)
          CalendarEvent(
            itemRef: ref,
            title: title,
            date: date,
            dateKind: kind,
            state: state,
            tagIds: tagIds,
            images: images,
          ),
    ];
  }
}

DateTime? _day(JsonObject record, String field) {
  final written = DateTime.tryParse(optionalText(record, field) ?? '')?.toUtc();
  return written == null
      ? null
      : DateTime(written.year, written.month, written.day);
}

List<MediaImage> _importImages(JsonObject record) => switch (record['movie']) {
  final JsonObject movie => readImages(movie),
  _ => const [],
};

String _importTitle(JsonObject record) => switch (record['movie']) {
  final JsonObject movie => requireText(movie, 'title'),
  _ => requireText(record, 'sourceTitle'),
};

final class RadarrWantedAdapter implements WantedControls {
  RadarrWantedAdapter(this._api, this._instanceId, {String? version})
    : sorts = _sortsOf(version);

  final RadarrApi _api;
  final String _instanceId;

  @override
  final List<WantedSort> sorts;

  @override
  Set<MediaKind> get monitorable => const {MediaKind.movie};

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
  }) => _withQueue(
    query,
    (wanted, extra) => wanted.missing(page: page, query: extra),
  );

  @override
  ServiceResult<ResultPage<LibraryItem>> cutoffUnmetBy(
    WantedQuery query, {
    int page = 1,
  }) => _withQueue(
    query,
    (wanted, extra) => wanted.cutoffUnmet(page: page, query: extra),
    cutoffs: true,
  );

  @override
  ServiceResult<void> setMonitored(List<ItemRef> items, bool monitored) {
    if (items.isEmpty) throw ArgumentError.value(items, 'items', 'is empty');
    for (final ref in items) {
      if (ref.instanceId != _instanceId || ref.kind != MediaKind.movie) {
        throw ArgumentError.value(ref, 'items', 'not a movie of this one');
      }
    }
    return _api.shared.bulkEdit(
      'movie/editor',
      idsField: 'movieIds',
      ids: [for (final ref in items) ref.remoteId],
      changes: BulkEdit(monitored: monitored),
    );
  }

  ServiceResult<ResultPage<LibraryItem>> _withQueue(
    WantedQuery query,
    ServiceResult<ResultPage<LibraryItem>> Function(
      ServarrWanted wanted,
      Map<String, List<String>> query,
    )
    list, {
    bool cutoffs = false,
  }) async => switch (await queuedMovies(_api)) {
    Ok(:final value) => await list(
      _wanted(
        value,
        cutoffs ? await readQualityCutoffs(_api.shared) : const {},
      ),
      {
        ..._order(query),
        'monitored': ['${query.monitored}'],
      },
    ),
    Err(:final error) => Err(error),
  };

  Map<String, List<String>> _order(WantedQuery query) {
    final supported = sorts.contains(query.sort);
    return {
      'sortKey': [_sortKey(supported ? query.sort : WantedSort.title)],
      'sortDirection': [
        supported && !query.ascending ? 'descending' : 'ascending',
      ],
    };
  }

  ServarrWanted _wanted(
    Map<int, QueueEffect> queued,
    Map<int, String> cutoffs,
  ) => ServarrWanted(
    _api.shared,
    item: (record) => readMovie(
      record,
      instanceId: _instanceId,
      state: movieState(
        record,
        queue: queued[record['id']] ?? QueueEffect.none,
      ),
      qualityCutoff: cutoffs[record['qualityProfileId']],
    ),
    query: const {},
  );
}

List<WantedSort> _sortsOf(String? version) {
  final major = int.tryParse(version?.split('.').first ?? '');
  return [
    WantedSort.title,
    WantedSort.inCinemas,
    WantedSort.digitalRelease,
    WantedSort.physicalRelease,
    if (major == 5) WantedSort.added,
    if (major != null && major >= 7) WantedSort.lastSearch,
  ];
}

String _sortKey(WantedSort sort) => switch (sort) {
  WantedSort.inCinemas => 'movieMetadata.inCinemas',
  WantedSort.digitalRelease => 'movieMetadata.digitalRelease',
  WantedSort.physicalRelease => 'movieMetadata.physicalRelease',
  WantedSort.added => 'movies.added',
  WantedSort.lastSearch => 'movies.lastSearchTime',
  _ => 'movieMetadata.sortTitle',
};
