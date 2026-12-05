library;

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../api/readarr_api.dart';
import '../models/json_fields.dart';
import '../models/library_record.dart';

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
    Ok(:final value) => _calendar(downloading: value).events(from, to),
    Err(:final error) => Err(error),
  };

  @override
  ServiceResult<List<ImportedItem>> recentlyAdded() =>
      _calendar().recentlyAdded();

  @override
  ServiceResult<List<ImportedItem>> importedOn(DateTime day) =>
      _calendar().importedOn(day);

  ServarrCalendar _calendar({Set<int> downloading = const {}}) =>
      ServarrCalendar(
        _api.shared,
        calendarEvents: (record) => _events(record, downloading: downloading),
        calendarQuery: _includeAuthor,
        importTitle: _importTitle,
        historyQuery: const {
          ..._includeAuthor,
          'includeBook': ['true'],
        },
        importEvent: 'bookFileImported',
      );

  List<CalendarEvent> _events(
    JsonObject record, {
    required Set<int> downloading,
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
        state: bookState(
          record,
          downloading: downloading.contains(id),
          now: DateTime.now().toUtc(),
        ),
      ),
    ];
  }
}

final class ReadarrWantedAdapter implements WantedProvider {
  ReadarrWantedAdapter(this._api);

  final ReadarrApi _api;

  @override
  ServiceResult<ResultPage<LibraryItem>> missing({int page = 1}) =>
      _read((wanted) => wanted.missing(page: page));

  @override
  ServiceResult<ResultPage<LibraryItem>> cutoffUnmet({int page = 1}) =>
      _read((wanted) => wanted.cutoffUnmet(page: page));

  ServiceResult<ResultPage<LibraryItem>> _read(
    ServiceResult<ResultPage<LibraryItem>> Function(ServarrWanted wanted) list,
  ) async => switch (await _queued(_api)) {
    Err(:final error) => Err(error),
    Ok(value: final downloading) => await list(
      ServarrWanted(
        _api.shared,
        item: (record) => _book(record, downloading: downloading),
        query: const {
          ..._includeAuthor,
          'sortKey': ['releaseDate'],
          'sortDirection': ['descending'],
        },
      ),
    ),
  };

  Book _book(JsonObject record, {required Set<int> downloading}) {
    final id = requireInt(record, 'id');
    return readBook(
      record,
      ref: _api.bookRef(id),
      author: _api.authorRef(requireInt(record, 'authorId')),
      authorName: embeddedAuthorName(record),
      state: bookState(
        record,
        downloading: downloading.contains(id),
        now: DateTime.now().toUtc(),
      ),
    );
  }
}

Future<Result<Set<int>, ServiceFailure>> _queued(ReadarrApi api) async =>
    switch (await api.queue()) {
      Ok(:final value) => Ok({
        for (final item in value) ?item.itemRef?.remoteId,
      }),
      Err(error: NotFound()) => const Err(ServerError(statusCode: 404)),
      Err(:final error) => Err(error),
    };

String _importTitle(JsonObject record) {
  final book = optionalText(objectIn(record, 'book'), 'title');
  if (book == null) return optionalText(record, 'sourceTitle') ?? '';
  return _title(optionalText(objectIn(record, 'author'), 'authorName'), book);
}

String _title(String? author, String book) => [?author, book].join(' - ');
