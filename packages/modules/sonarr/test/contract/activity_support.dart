import 'dart:convert';

import 'package:core/core.dart';

import 'support.dart';

const unmatchedDownload = 'ABCDEF0000000000000000000000000000000001';
const noEpisodesDownload = 'ABCDEF0000000000000000000000000000000003';
const pairDownload = 'ABCDEF0000000000000000000000000000000004';

const _manualImports = {
  unmatchedDownload: 'activity_manualimport_unmatched',
  noEpisodesDownload: 'activity_manualimport_no_episodes',
  pairDownload: 'activity_manualimport',
};

class ActivityServer extends FakeSonarr {
  ActivityServer() {
    queue
      ..clear()
      ..addAll(pageRecords('activity_queue'));
  }

  final events = pageRecords('activity_history');

  final eventsAfter = records('activity_history_since');

  final blocked = pageRecords('activity_blocklist');

  Result<ServiceResponse, HttpError>? writeAnswer;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final path = request.path.replaceFirst('api/v3/', '');
    final answer = request.method == HttpMethod.get
        ? _read(path, request.query)
        : writeAnswer ?? _written(request.method, path);
    if (answer == null) return super.send(request);
    requests.add(request);
    return always ?? overrides[path] ?? answer;
  }

  Result<ServiceResponse, HttpError>? _read(
    String path,
    Map<String, List<String>> query,
  ) => switch (path) {
    'history' when !query.containsKey('episodeId') => _page(events, query),
    'history/since' => _json(eventsAfter),
    'blocklist' => _page(blocked, query),
    'manualimport' => _json(
      switch (_manualImports[query['downloadId']?.single]) {
        final name? => records(name),
        null => const <Object>[],
      },
    ),
    'qualitydefinition' => _json(records('activity_qualitydefinition')),
    'language' => _json(records('activity_language')),
    _ => null,
  };

  Result<ServiceResponse, HttpError>? _written(HttpMethod method, String path) {
    if (method == HttpMethod.delete) {
      if (path == 'queue/bulk') return FakeSonarr.body('{}', write: true);
      if (RegExp(r'^(queue/\d+|blocklist/(\d+|bulk))$').hasMatch(path)) {
        return FakeSonarr.body('', write: true);
      }
    }
    if (method == HttpMethod.post) {
      if (RegExp(r'^(queue/grab|history/failed)/\d+$').hasMatch(path)) {
        return FakeSonarr.body('{}', write: true);
      }
      if (path == 'manualimport') {
        return _json(records('activity_manualimport_reprocess'));
      }
      if (path == 'command') {
        return _json(record('activity_command_manualimport'), status: 201);
      }
    }
    return null;
  }

  Result<ServiceResponse, HttpError> _page(
    List<Map<String, Object?>> all,
    Map<String, List<String>> query,
  ) {
    final page = int.parse(query['page']?.single ?? '1');
    final size = int.parse(query['pageSize']?.single ?? '10');
    return _json({
      'page': page,
      'pageSize': size,
      'totalRecords': all.length,
      'records': all.skip((page - 1) * size).take(size).toList(),
    });
  }

  Result<ServiceResponse, HttpError> _json(Object? json, {int status = 200}) =>
      FakeSonarr.body(jsonEncode(json), status: status);
}

class ActivityHarness extends Harness {
  ActivityHarness() : this._(ActivityServer());

  ActivityHarness._(this.activity) : super(server: activity);

  final ActivityServer activity;

  List<String> get asked => [
    for (final request in activity.requests)
      '${request.method.name} ${request.path}',
  ];
}

String line(HttpMethod method, String path) => '${method.name} api/v3/$path';

Object? sentBody(ServiceRequest request) =>
    jsonDecode(jsonEncode((request.body! as JsonBody).value));
