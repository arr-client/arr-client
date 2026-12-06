import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _paths = {
  'calendar',
  'history',
  'history/since',
  'wanted/missing',
  'wanted/cutoff',
  'health',
  'diskspace',
};

class FakeOverview extends FakeSonarr {
  final calendar = records('overview_calendar');

  final imports = records('overview_history_since');

  final missing = pageRecords('overview_wanted_missing');
  final cutoff = pageRecords('overview_wanted_cutoff');
  final healthIssues = records('overview_health');
  final disks = records('overview_diskspace');

  void enqueue(int id) => queue.add({
    ...queue.firstWhere(
      (r) =>
          r['trackedDownloadState'] == 'downloading' && r['status'] == 'queued',
    ),
    'id': id,
    'episodeId': id,
  });

  void breaks(String path, {int status = 500}) =>
      overrides[path] = FakeSonarr.body('{}', status: status);

  List<ServiceRequest> asked(String path) => [
    for (final request in requests)
      if (request.path == 'api/v3/$path') request,
  ];

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final path = request.path.substring('api/v3/'.length);
    if (!_paths.contains(path) || request.query.containsKey('episodeId')) {
      return super.send(request);
    }
    requests.add(request);
    if (request.method != HttpMethod.get) {
      throw StateError('The overview only reads');
    }
    return always ??
        overrides[path] ??
        FakeSonarr.body(jsonEncode(_overview(path, request.query)));
  }

  Object _overview(String path, Map<String, List<String>> query) {
    String? one(String name) => query[name]?.single;

    List<Map<String, Object?>> embedded(Iterable<Map<String, Object?>> all) => [
      for (final record in all)
        {...record}..removeWhere(
          (key, _) =>
              (key == 'series' && one('includeSeries') != 'true') ||
              (key == 'episode' && one('includeEpisode') != 'true'),
        ),
    ];

    Iterable<Map<String, Object?>> ofType() => imports.where(
      (record) => switch (one('eventType')) {
        null => true,
        '3' || 'downloadFolderImported' =>
          record['eventType'] == 'downloadFolderImported',
        _ => false,
      },
    );

    DateTime? date(Map<String, Object?> record, String field) =>
        DateTime.tryParse('${record[field]}');

    Map<String, Object?> page(List<Map<String, Object?>> all) {
      final number = int.parse(one('page') ?? '1');
      final size = int.parse(one('pageSize') ?? '10');
      return {
        'page': number,
        'pageSize': size,
        'totalRecords': all.length,
        'records': all.skip((number - 1) * size).take(size).toList(),
      };
    }

    switch (path) {
      case 'calendar':
        final start = DateTime.parse(one('start')!);
        final end = DateTime.parse(one('end')!);
        return embedded(
          calendar.where((record) {
            if (record['monitored'] == false && one('unmonitored') != 'true') {
              return false;
            }
            final aired = date(record, 'airDateUtc');
            return aired == null ||
                (!aired.isBefore(start) && !aired.isAfter(end));
          }),
        );
      case 'history/since':
        final since = DateTime.parse(one('date')!);
        return embedded(
          ofType().where(
            (record) => date(record, 'date')?.isBefore(since) != true,
          ),
        );
      case 'history':
        final newestFirst = ofType().toList()
          ..sort((a, b) => '${b['date']}'.compareTo('${a['date']}'));
        return page(embedded(newestFirst));
      case 'wanted/missing':
        return page(embedded(missing));
      case 'wanted/cutoff':
        return page(embedded(cutoff));
      case 'health':
        return healthIssues;
      default:
        return disks;
    }
  }
}

void rename(Map<String, Object?> record, String series, String episode) {
  final about = switch (record['episode']) {
    final Map<String, Object?> embedded => {...embedded},
    _ => record,
  };
  about['title'] = episode;
  if (!identical(about, record)) record['episode'] = about;
  record['series'] = {
    ...record['series']! as Map<String, Object?>,
    'title': series,
  };
}

Matcher titled(String series, String number, String episode) => matches(
  RegExp(
    '^${RegExp.escape(series)}\\b.*\\b$number\\b.*${RegExp.escape(episode)}\$',
  ),
);
