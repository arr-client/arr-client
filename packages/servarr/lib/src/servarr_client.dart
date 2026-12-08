import 'dart:convert';
import 'dart:math';

import 'package:core/core.dart';

import 'activity/blocklist_record.dart';
import 'activity/manual_import_records.dart';
import 'activity/servarr_import_mapping.dart';
import 'json_reading.dart';
import 'manage/release_record.dart';
import 'records/command_record.dart';
import 'records/health_record.dart';
import 'records/history_record.dart';
import 'records/import_record.dart' show importEventNumber;
import 'records/option_record.dart';
import 'records/queue_record.dart';
import 'servarr_refs.dart';
import 'servarr_status.dart';

part 'activity/servarr_activity.dart';
part 'manage/servarr_manage.dart';

final class ServarrClient with _ServarrActivity, _ServarrManage {
  ServarrClient(
    this._http, {
    required this._apiPath,
    required this._includeUnknownParameter,
    required this.refs,
    this._hasMetadataProfiles = false,
    this._correctsLanguages = true,
  });

  static const _queuePageSize = 250;
  static const _historyPageSize = 50;

  final ServiceHttpClient _http;
  final String _apiPath;
  final String _includeUnknownParameter;
  final bool _hasMetadataProfiles;
  final bool _correctsLanguages;

  final ServarrRefs Function(JsonObject record) refs;

  @override
  ServarrClient get _client => this;

  ServiceResult<ServarrStatus> status() => read('system/status', (json) {
    final status = asObject(json);
    return (
      appName: requireString(status, 'appName'),
      version: requireString(status, 'version'),
    );
  });

  ServiceResult<List<ServerOption>> options() async {
    final options = <ServerOption>[];
    for (final (path, option) in [
      ('qualityprofile', qualityProfileOption),
      if (_hasMetadataProfiles) ('metadataprofile', metadataProfileOption),
      ('rootfolder', rootFolderOption),
      ('tag', tagOption),
    ]) {
      switch (await read(
        path,
        (json) => asObjects(json).map(option).toList(),
      )) {
        case Ok(:final value):
          options.addAll(value);
        case Err(:final error):
          return Err(error);
      }
    }
    return Ok(options);
  }

  ServiceResult<List<QueueItem>> queue({
    Map<String, List<String>> query = const {},
    QueueEpisode? Function(JsonObject record)? episode,
    QueueDetails? Function(JsonObject record)? details,
    QueueMovie? Function(JsonObject record)? movie,
    QueueAlbum? Function(JsonObject record)? album,
    QueueBook? Function(JsonObject record)? book,
  }) async {
    final items = <int, QueueItem>{};
    for (var number = 1; ; number++) {
      final result = await read(
        'queue',
        (json) => readPage(
          json,
          (record) => queueItem(
            record,
            refs(record),
            episode: episode,
            details: details,
            movie: movie,
            album: album,
            book: book,
          ),
        ),
        query: {
          ...query,
          'page': ['$number'],
          'pageSize': ['$_queuePageSize'],
          _includeUnknownParameter: ['true'],
        },
      );
      switch (result) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          final before = items.length;
          for (final item in value.records) {
            items.putIfAbsent(item.id, () => item);
          }
          if (items.length == before ||
              number * value.pageSize >= value.totalRecords) {
            return Ok(items.values.toList());
          }
      }
    }
  }

  ServiceResult<ResultPage<HistoryEvent>> history({
    int page = 1,
    Map<String, List<String>> filter = const {},
    QueueEpisode? Function(JsonObject record)? episode,
    List<MediaImage> Function(JsonObject record)? images,
  }) => read(
    'history',
    (json) {
      final paged = readPage(
        json,
        (record) => historyEvent(
          record,
          refs(record),
          episode: episode,
          images: images,
        ),
      );
      return ResultPage(
        items: paged.records,
        page: page,
        hasMore: page * paged.pageSize < paged.totalRecords,
      );
    },
    query: {
      ...filter,
      'page': ['$page'],
      'pageSize': ['$_historyPageSize'],
      'sortKey': ['date'],
      'sortDirection': ['descending'],
    },
  );

  ServiceResult<Command> commandStatus(int commandId) =>
      read('command/$commandId', (json) => readCommand(asObject(json)));

  ServiceResult<List<HistoryEvent>> itemHistory(
    String path, {
    required Map<String, List<String>> query,
    List<MediaImage> Function(JsonObject record)? images,
    JsonObject Function(JsonObject record)? completed,
  }) => read(path, (json) {
    final events = [
      for (final record in asObjects(json).map(completed ?? (r) => r))
        historyEvent(record, refs(record), images: images),
    ];
    return events..sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.id.compareTo(a.id);
    });
  }, query: query);

  ServiceResult<List<HealthIssue>> health() =>
      read('health', (json) => asObjects(json).map(healthIssue).toList());

  ServiceResult<T> read<T>(
    String path,
    T Function(Object? json) decode, {
    Map<String, List<String>> query = const {},
  }) => _send(HttpMethod.get, path, decode, query: query);

  ServiceResult<T> _send<T>(
    HttpMethod method,
    String path,
    T Function(Object? json) decode, {
    Map<String, List<String>> query = const {},
    RequestBody? body,
    Duration? timeout,
  }) async {
    final request = ServiceRequest(
      method,
      '$_apiPath/$path',
      query: query,
      body: body,
      timeout: timeout,
    );
    switch (await _http.send(request)) {
      case Err(:final error):
        return Err(error.failure);
      case Ok(:final value):
        try {
          return Ok(decode(jsonDecode(value.text)));
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }
}
