import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';
import 'package:servarr/servarr.dart';

import 'support.dart';

const _any = ParamRule.any();
const _nonEmpty = ParamRule.nonEmpty();
const _flag = ParamRule.only({'true', 'false'}, required: false);
const _paging = {
  'page': _any,
  'pageSize': _any,
  'sortKey': _any,
  'sortDirection': _any,
};

AllowList _allowList(Service service) {
  final includes = {for (final name in service.historyQuery.keys) name: _flag};
  final series = {if (service == sonarr) 'includeSeries': _flag};
  return AllowList([
    AllowedRequest.read('api/v3/health'),
    AllowedRequest.read('api/v3/diskspace'),
    AllowedRequest.read(
      'api/v3/calendar',
      query: {
        'start': _any,
        'end': _any,
        'unmonitored': _flag,
        'tags': _any,
        ...series,
      },
    ),
    AllowedRequest.read(
      'api/v3/history',
      query: {..._paging, 'eventType': _any, ...includes},
    ),
    AllowedRequest.read(
      'api/v3/history/since',
      query: {'date': _nonEmpty, 'eventType': _any, ...includes},
    ),
    for (final path in ['wanted/missing', 'wanted/cutoff'])
      AllowedRequest.read(
        'api/v3/$path',
        query: {..._paging, 'monitored': _flag, ...series},
      ),
  ]);
}

extension OverviewService on Service {
  Map<String, List<String>> get historyQuery => this == radarr
      ? const {
          'includeMovie': ['true'],
        }
      : const {
          'includeSeries': ['true'],
          'includeEpisode': ['true'],
        };

  Map<String, List<String>> get itemQuery => this == radarr
      ? const {}
      : const {
          'includeSeries': ['true'],
        };

  ServarrClient overviewClient(FakeServer server) => ServarrClient(
    AllowListClient(_allowList(this), server),
    apiPath: 'api/v3',
    includeUnknownParameter: includeUnknown,
    refs: refs,
  );

  ServarrCalendar calendar(
    FakeServer server, {
    List<CalendarEvent> Function(JsonObject record)? events,
    DateTime Function(int year, int month, int day)? startOfDay,
  }) {
    final client = overviewClient(server);
    final calendarEvents =
        events ?? (this == radarr ? _movieEvents : _episodeEvents);
    return startOfDay == null
        ? ServarrCalendar(
            client,
            calendarEvents: calendarEvents,
            calendarQuery: itemQuery,
            importTitle: importTitle,
            historyQuery: historyQuery,
          )
        : ServarrCalendar(
            client,
            calendarEvents: calendarEvents,
            calendarQuery: itemQuery,
            importTitle: importTitle,
            historyQuery: historyQuery,
            startOfDay: startOfDay,
          );
  }

  ServarrWanted wanted(FakeServer server) => ServarrWanted(
    overviewClient(server),
    item: this == radarr ? _movie : _episode,
    query: itemQuery,
  );

  String importTitle(JsonObject record) => this == radarr
      ? _field(record, 'movie', 'title')
      : '${_field(record, 'series', 'title')} - '
            '${_field(record, 'episode', 'title')}';

  ItemRef itemOf(int remoteId) => ItemRef(
    instanceId: instanceId,
    kind: this == radarr ? MediaKind.movie : MediaKind.episode,
    remoteId: remoteId,
  );

  JsonObject import(int id, {required DateTime date, int? item, int? newId}) {
    final record = list('overview_history_since')
        .singleWhere((record) => record['id'] == id);
    record['date'] = date.toUtc().toIso8601String();
    if (newId != null) record['id'] = newId;
    if (item != null) {
      record[this == radarr ? 'movieId' : 'episodeId'] = item;
    }
    return record;
  }
}

String _field(JsonObject record, String object, String field) =>
    switch (record[object]) {
      final JsonObject value => value[field]! as String,
      _ => record['sourceTitle']! as String,
    };

ItemState _state(JsonObject record) =>
    record['hasFile'] == true ? ItemState.downloaded : ItemState.missing;

List<CalendarEvent> _movieEvents(JsonObject record) => [
  for (final (field, kind) in const [
    ('inCinemas', CalendarDateKind.inCinemas),
    ('digitalRelease', CalendarDateKind.digitalRelease),
    ('physicalRelease', CalendarDateKind.physicalRelease),
  ])
    if (record[field] case final String date)
      CalendarEvent(
        itemRef: radarr.itemOf(record['id']! as int),
        title: record['title']! as String,
        date: DateTime.parse(date),
        dateKind: kind,
        state: _state(record),
      ),
];

List<CalendarEvent> _episodeEvents(JsonObject record) => [
  if (record['airDateUtc'] case final String date)
    CalendarEvent(
      itemRef: sonarr.itemOf(record['id']! as int),
      title: record['title']! as String,
      date: DateTime.parse(date),
      dateKind: CalendarDateKind.airDate,
      state: _state(record),
    ),
];

LibraryItem _movie(JsonObject record) {
  final title = record['title'];
  if (title is! String) throw const FormatException('No title');
  return Movie(
    ref: radarr.itemOf(record['id']! as int),
    title: title,
    sortTitle: title,
    monitored: record['monitored']! as bool,
    state: _state(record),
  );
}

LibraryItem _episode(JsonObject record) {
  final title = record['title'];
  if (title is! String) throw const FormatException('No title');
  return Episode(
    ref: sonarr.itemOf(record['id']! as int),
    title: title,
    sortTitle: title,
    monitored: record['monitored']! as bool,
    state: _state(record),
    seasonNumber: record['seasonNumber']! as int,
    episodeNumber: record['episodeNumber']! as int,
    hasFile: record['hasFile']! as bool,
  );
}
