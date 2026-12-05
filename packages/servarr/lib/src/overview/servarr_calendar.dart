import 'package:core/core.dart';

import '../json_reading.dart';
import '../records/import_record.dart';
import '../servarr_client.dart';

final class ServarrCalendar implements CalendarProvider {
  ServarrCalendar(
    this._client, {
    required this._calendarEvents,
    required this._calendarQuery,
    required this._importTitle,
    required this._historyQuery,
    this._importImages,
    this._importEvent = downloadFolderImported,
    this._startOfDay = _localMidnight,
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
  final String _importEvent;
  final DateTime Function(int year, int month, int day) _startOfDay;

  static DateTime _localMidnight(int year, int month, int day) =>
      DateTime(year, month, day);

  @override
  ServiceResult<List<CalendarEvent>> events(DateTime from, DateTime to) =>
      _client.read(
        'calendar',
        (json) {
          final events = [
            for (final record in asObjects(json))
              for (final event in _calendarEvents(record))
                if (!event.date.isBefore(from) && event.date.isBefore(to))
                  event,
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
          'start': [_wireDate(from.subtract(_calendarMargin))],
          'end': [_wireDate(to.add(_calendarMargin))],
        },
      );

  @override
  ServiceResult<List<ImportedItem>> recentlyAdded() => _client.read(
    'history',
    (json) => _imports(readPage(json, (record) => record).records),
    query: {
      ..._historyQuery,
      'page': ['1'],
      'pageSize': ['$_recentPageSize'],
      'sortKey': ['date'],
      'sortDirection': ['descending'],
      'eventType': [importEventNumber],
    },
  );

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
    title: _importTitle,
    images: _importImages,
    eventWord: _importEvent,
    within: within,
  );

  static String _wireDate(DateTime instant) =>
      instant.toUtc().toIso8601String();
}
