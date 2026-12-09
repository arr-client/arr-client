library;

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../api/readarr_api.dart';
import '../models/json_fields.dart';
import '../models/library_record.dart';
import '../models/media_record.dart';
import 'queued_books.dart';

const _includeAuthor = {
  'includeAuthor': ['true'],
};

final class ReadarrCalendarAdapter implements CalendarProvider {
  ReadarrCalendarAdapter(this._api);

  final ReadarrApi _api;

  @override
  ServiceResult<List<CalendarEvent>> events(
    DateTime from,
    DateTime to, {
    bool unmonitored = false,
  }) async => switch (await _queued(_api)) {
    Ok(:final value) => _calendar(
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

  ServarrCalendar _calendar({QueueEffects queued = const {}}) =>
      ServarrCalendar(
        _api.shared,
        calendarEvents: (record) => _events(record, queued: queued),
        calendarQuery: _includeAuthor,
        importTitle: _importTitle,
        importImages: embeddedBookImages,
        historyQuery: const {
          ..._includeAuthor,
          'includeBook': ['true'],
        },
        importEvent: 'bookFileImported',
      );

  List<CalendarEvent> _events(
    JsonObject record, {
    required QueueEffects queued,
  }) {
    final id = requireInt(record, 'id');
    final released = optionalTime(record, 'releaseDate');
    if (released == null) return const [];
    return [
      CalendarEvent(
        itemRef: _api.bookRef(id),
        title: _title(embeddedAuthorName(record), requireText(record, 'title')),
        date: DateTime(released.year, released.month, released.day),
        dateKind: CalendarDateKind.releaseDate,
        images: readImages(record['images']),
        state: bookState(
          _underItsAuthor(record),
          queue: queued[_api.bookRef(id)] ?? QueueEffect.none,
          now: DateTime.now().toUtc(),
        ),
      ),
    ];
  }
}

final class ReadarrWantedAdapter implements WantedDefaultOrder {
  ReadarrWantedAdapter(this._api);

  final ReadarrApi _api;

  @override
  WantedQuery get defaultOrder =>
      const WantedQuery(sort: WantedSort.releaseDate);

  @override
  List<WantedSort> get sorts => const [
    WantedSort.releaseDate,
    WantedSort.title,
    WantedSort.artist,
    WantedSort.lastSearch,
  ];

  @override
  Set<MediaKind> get monitorable => const {MediaKind.book};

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
    (wanted, extra) => wanted.cutoffUnmet(page: page, query: extra),
  );

  @override
  ServiceResult<void> setMonitored(List<ItemRef> items, bool monitored) {
    if (items.isEmpty) throw ArgumentError.value(items, 'items', 'is empty');
    for (final ref in items) {
      if (ref.instanceId != _api.instanceId || ref.kind != MediaKind.book) {
        throw ArgumentError.value(ref, 'items', 'not a book of this one');
      }
    }
    return _api.monitorBooks([
      for (final ref in items) ref.remoteId,
    ], monitored: monitored);
  }

  ServiceResult<ResultPage<LibraryItem>> _read(
    WantedQuery query,
    ServiceResult<ResultPage<LibraryItem>> Function(
      ServarrWanted wanted,
      Map<String, List<String>> query,
    )
    list,
  ) async => switch (await _queued(_api)) {
    Err(:final error) => Err(error),
    Ok(value: final queued) => await list(
      ServarrWanted(
        _api.shared,
        item: (record) => _book(record, queued: queued),
        query: _includeAuthor,
      ),
      {
        ..._order(query),
        'monitored': ['${query.monitored}'],
      },
    ),
  };

  Map<String, List<String>> _order(WantedQuery query) {
    final supported = sorts.contains(query.sort);
    return {
      'sortKey': [_sortKey(supported ? query.sort : WantedSort.releaseDate)],
      'sortDirection': [
        supported && query.ascending ? 'ascending' : 'descending',
      ],
    };
  }

  Book _book(JsonObject record, {required QueueEffects queued}) {
    final id = requireInt(record, 'id');
    return readBook(
      record,
      ref: _api.bookRef(id),
      author: _api.authorRef(requireInt(record, 'authorId')),
      authorName: embeddedAuthorName(record),
      state: bookState(
        _underItsAuthor(record),
        queue: queued[_api.bookRef(id)] ?? QueueEffect.none,
        now: DateTime.now().toUtc(),
      ),
    );
  }
}

String _sortKey(WantedSort sort) => switch (sort) {
  WantedSort.title => 'books.title',
  WantedSort.artist => 'authorMetadata.sortName',
  WantedSort.lastSearch => 'books.lastSearchTime',
  _ => 'releaseDate',
};

JsonObject _underItsAuthor(JsonObject record) => {
  ...record,
  if (objectIn(record, 'author')['monitored'] == false) 'monitored': false,
};

Future<Result<QueueEffects, ServiceFailure>> _queued(ReadarrApi api) async =>
    switch (await api.queue()) {
      Ok(:final value) => Ok(bookEffects(value)),
      Err(error: NotFound()) => const Err(ServerError(statusCode: 404)),
      Err(:final error) => Err(error),
    };

String _importTitle(JsonObject record) {
  final book = optionalText(objectIn(record, 'book'), 'title');
  if (book == null) return optionalText(record, 'sourceTitle') ?? '';
  return _title(optionalText(objectIn(record, 'author'), 'authorName'), book);
}

String _title(String? author, String book) => [?author, book].join(' - ');
