import 'package:core/core.dart';

import '../json_reading.dart';
import '../records/import_record.dart';
import '../servarr_client.dart';

final class RecentReading {
  const RecentReading({
    required this.items,
    required this.within,
    required this.maxPages,
  });

  final int items;

  final Duration within;

  final int maxPages;
}

final class ServarrCalendar implements CalendarProvider {
  ServarrCalendar(
    this._client, {
    required this._calendarEvents,
    required this._calendarQuery,
    required this._importTitle,
    required this._historyQuery,
    this._importImages,
    this._importGroupTitle,
    this._importEvent = downloadFolderImported,
    this._startOfDay = _localMidnight,
    this._recentReading,
    this._now = DateTime.now,
  });

  static const _recentPageSize = 50;

  static const _calendarMargin = Duration(days: 1);

  static const _sinceMargin = Duration(seconds: 1);

  final ServarrClient _client;
  final List<CalendarEvent> Function(JsonObject record) _calendarEvents;
  final Map<String, List<String>> _calendarQuery;
  final String Function(JsonObject record) _importTitle;
  final Map<String, List<String>> _historyQuery;
  final List<MediaImage> Function(JsonObject record)? _importImages;
  final String? Function(JsonObject record)? _importGroupTitle;
  final String _importEvent;
  final DateTime Function(int year, int month, int day) _startOfDay;
  final RecentReading? _recentReading;
  final DateTime Function() _now;

  static DateTime _localMidnight(int year, int month, int day) =>
      DateTime(year, month, day);

  @override
  ServiceResult<List<CalendarEvent>> events(
    DateTime from,
    DateTime to, {
    bool unmonitored = false,
  }) => _client.read(
    'calendar',
    (json) {
      final events = [
        for (final record in asObjects(json))
          for (final event in _calendarEvents(record))
            if (!event.date.isBefore(from) && event.date.isBefore(to)) event,
      ];
      final ordered = events.indexed.toList()
        ..sort((a, b) {
          final byDate = a.$2.date.compareTo(b.$2.date);
          return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
        });
      return [for (final (_, event) in ordered) event];
    },
    query: {
      ..._calendarQuery,
      if (unmonitored) 'unmonitored': ['true'],
      'start': [_wireDate(from.subtract(_calendarMargin))],
      'end': [_wireDate(to.add(_calendarMargin))],
    },
  );

  @override
  ServiceResult<List<ImportedItem>> recentlyAdded() {
    final reading = _recentReading;
    if (reading == null) {
      return _client.read(
        'history',
        (json) => _imports(readPage(json, (record) => record).records),
        query: _recentQuery(1),
      );
    }
    return _recentPages(reading);
  }

  Map<String, List<String>> _recentQuery(int page) => {
    ..._historyQuery,
    'page': ['$page'],
    'pageSize': ['$_recentPageSize'],
    'sortKey': ['date'],
    'sortDirection': ['descending'],
    'eventType': [importEventNumber],
  };

  ServiceResult<List<ImportedItem>> _recentPages(RecentReading reading) async {
    final since = _now().subtract(reading.within);
    final records = <JsonObject>[];
    var coverage = ImportCoverage.complete;
    ServiceFailure? interruption;
    for (var page = 1; page <= reading.maxPages; page++) {
      final result = await _client.read('history', (json) {
        final read = readPage(json, (record) => record);
        _imports(read.records);
        return (
          records: read.records,
          total: read.totalRecords,
          older: read.records.any((record) => _before(record, since)),
        );
      }, query: _recentQuery(page));
      switch (result) {
        case Err(:final error):
          if (page == 1) return Err(error);
          coverage = ImportCoverage.interrupted;
          interruption = error;
        case Ok(:final value):
          records.addAll(value.records);
          final reached =
              value.records.isEmpty ||
              page * _recentPageSize >= value.total ||
              value.older ||
              _imports(records).length >= reading.items;
          if (!reached && page == reading.maxPages) {
            coverage = ImportCoverage.capped;
          }
          if (!reached) continue;
      }
      break;
    }
    return Ok(
      RecentImports(
        _imports(records),
        coverage: coverage,
        interruption: interruption,
      ),
    );
  }

  static bool _before(JsonObject record, DateTime since) =>
      DateTime.parse(requireString(record, 'date')).isBefore(since);

  @override
  ServiceResult<List<ImportedItem>> importedOn(DateTime day) {
    final start = _startOfDay(day.year, day.month, day.day);
    final end = _startOfDay(day.year, day.month, day.day + 1);
    return _client.read(
      'history/since',
      (json) => _imports(
        asObjects(json),
        within: (importedAt) =>
            !importedAt.isBefore(start) && importedAt.isBefore(end),
      ),
      query: {
        ..._historyQuery,
        'date': [_wireDate(start.subtract(_sinceMargin))],
        'eventType': [importEventNumber],
      },
    );
  }

  List<ImportedItem> _imports(
    List<JsonObject> records, {
    bool Function(DateTime importedAt)? within,
  }) => importedItems(
    records,
    itemRef: (record) => _client.refs(record).item,
    parentRef: (record) => _client.refs(record).parent,
    title: _importTitle,
    groupTitle: _importGroupTitle,
    images: _importImages,
    eventWord: _importEvent,
    within: within,
  );

  static String _wireDate(DateTime instant) =>
      instant.toUtc().toIso8601String();
}
