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
          {
            ...record,
            if (objectIn(record, 'author')['monitored'] == false)
              'monitored': false,
          },
          queue: queued[_api.bookRef(id)] ?? QueueEffect.none,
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
    Ok(value: final queued) => await list(
      ServarrWanted(
        _api.shared,
        item: (record) => _book(record, queued: queued),
        query: const {
          ..._includeAuthor,
          'sortKey': ['releaseDate'],
          'sortDirection': ['descending'],
        },
      ),
    ),
  };

  Book _book(JsonObject record, {required QueueEffects queued}) {
    final id = requireInt(record, 'id');
    return readBook(
      record,
      ref: _api.bookRef(id),
      author: _api.authorRef(requireInt(record, 'authorId')),
      authorName: embeddedAuthorName(record),
      state: bookState(
        record,
        queue: queued[_api.bookRef(id)] ?? QueueEffect.none,
        now: DateTime.now().toUtc(),
      ),
    );
  }
}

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
