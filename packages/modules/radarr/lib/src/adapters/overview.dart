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

final class RadarrWantedAdapter implements WantedProvider {
  RadarrWantedAdapter(this._api, this._instanceId);

  final RadarrApi _api;
  final String _instanceId;

  @override
  ServiceResult<ResultPage<LibraryItem>> missing({int page = 1}) =>
      _withQueue((wanted) => wanted.missing(page: page));

  @override
  ServiceResult<ResultPage<LibraryItem>> cutoffUnmet({int page = 1}) =>
      _withQueue((wanted) => wanted.cutoffUnmet(page: page));

  ServiceResult<ResultPage<LibraryItem>> _withQueue(
    ServiceResult<ResultPage<LibraryItem>> Function(ServarrWanted wanted) list,
  ) async => switch (await queuedMovies(_api)) {
    Ok(:final value) => await list(_wanted(value)),
    Err(:final error) => Err(error),
  };

  ServarrWanted _wanted(Map<int, QueueEffect> queued) => ServarrWanted(
    _api.shared,
    item: (record) => readMovie(
      record,
      instanceId: _instanceId,
      state: movieState(
        record,
        queue: queued[record['id']] ?? QueueEffect.none,
      ),
    ),
    query: const {
      'sortKey': ['movieMetadata.sortTitle'],
      'sortDirection': ['ascending'],
    },
  );
}
