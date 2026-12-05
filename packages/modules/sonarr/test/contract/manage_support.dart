import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const noSuchSeries = 'Expected query to return 1 rows but returned 0';

class ManageServer extends FakeSonarr {
  Map<String, Object?> item = record('manage_series');

  Map<String, Object?> command = record('manage_command_done');

  Result<ServiceResponse, HttpError>? writeAnswer;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final path = request.path.replaceFirst('api/v3/', '');
    final read = request.method == HttpMethod.get;
    final answer = read
        ? overrides[path] ?? _read(path, request.query)
        : writeAnswer ?? _written(request, path);
    if (answer == null) {
      if (read) return super.send(request);
      fail('not a write of managing: ${request.method.name} $path');
    }
    requests.add(request);
    return always ?? answer;
  }

  Result<ServiceResponse, HttpError>? _read(
    String path,
    Map<String, List<String>> query,
  ) {
    if (path == 'series/1') return _json(item);
    if (path == 'release') {
      return _json(
        records(
          query.containsKey('seasonNumber')
              ? 'manage_releases_season'
              : 'manage_releases',
        ),
      );
    }
    if (path == 'command/${command['id']}') return _json(command);
    if (path == 'episodefile' && query['seriesId']?.single == '1') {
      return _json(records('manage_episodefile'));
    }
    return null;
  }

  Result<ServiceResponse, HttpError>? _written(
    ServiceRequest request,
    String path,
  ) {
    Result<ServiceResponse, HttpError> answer(String body, int status) =>
        FakeSonarr.body(body, status: status, write: true);

    switch (request.method) {
      case HttpMethod.post:
        if (path == 'release') {
          return answer(jsonEncode(sentBody(request)), 200);
        }
        if (path == 'seasonpass') return answer('{}', 202);
        if (path == 'command') {
          final name = (sentBody(request)! as Map<String, Object?>)['name'];
          return answer(jsonEncode(record(commandFixtures[name]!)), 201);
        }
      case HttpMethod.put:
        if (path == 'series/1') return answer(jsonEncode(item), 202);
        if (path == 'series/editor' || path == 'episode/monitor') {
          return answer('[]', 202);
        }
      case HttpMethod.delete:
        if (RegExp(r'^(series|episodefile)/\d+$').hasMatch(path)) {
          return answer('', 200);
        }
      default:
    }
    return null;
  }

  Result<ServiceResponse, HttpError> _json(Object? json) =>
      FakeSonarr.body(jsonEncode(json));
}

const commandFixtures = {
  'EpisodeSearch': 'manage_command_search_episode',
  'SeasonSearch': 'manage_command_search_season',
  'SeriesSearch': 'manage_command_search_series',
  'RefreshSeries': 'manage_command_refresh',
  'RescanSeries': 'manage_command_rescan',
};

class ManageHarness extends Harness {
  ManageHarness() : this._(ManageServer());

  ManageHarness._(this.sonarr) : super(server: sonarr);

  final ManageServer sonarr;

  List<String> get asked => [
    for (final request in sonarr.requests)
      '${request.method.name} ${request.path}',
  ];

  Future<List<int>> cachedSeries() async => [
    for (final item in (await ok(library.cachedList()))!.value)
      item.ref.remoteId,
  ];
}

String line(HttpMethod method, String path) => '${method.name} api/v3/$path';

Object? sentBody(ServiceRequest request) =>
    jsonDecode(jsonEncode((request.body! as JsonBody).value));

MediaTarget series([int id = 1]) => MediaTarget(seriesRef(id));

MediaTarget season(int number, [int id = 1]) =>
    MediaTarget(seriesRef(id), seasonNumber: number);

MediaTarget episode([int id = 31]) => MediaTarget(episodeRef(id));

const movie = MediaTarget(
  ItemRef(instanceId: instanceId, kind: MediaKind.movie, remoteId: 1),
);

Future<void> expectProgrammingError(Future<Object?> Function() call) =>
    expectLater(Future.sync(call), throwsArgumentError);

final transportFailures = <String, (Result<ServiceResponse, HttpError>, Type)>{
  'an unreachable server': (const Err(HttpError(Unreachable())), Unreachable),
  'a rejected key': (FakeSonarr.body('', status: 401), AuthFailed),
  'a refusal': (FakeSonarr.body('', status: 403), Forbidden),
  'a conflict': (FakeSonarr.body('', status: 409), Conflict),
  'rejected values': (FakeSonarr.body('[]', status: 400), Validation),
  'a server error': (
    FakeSonarr.body('{"message":"Example"}', status: 500),
    ServerError,
  ),
  'a login page': (
    FakeSonarr.body(
      '<!doctype html><title>Sign in</title>',
      contentType: 'text/html',
    ),
    ProxyInterception,
  ),
};

final writeFailures = <String, (Result<ServiceResponse, HttpError>, Type)>{
  ...transportFailures,
  'an unknown outcome': (
    const Err(HttpError(OutcomeUnknown())),
    OutcomeUnknown,
  ),
};

const elsewhere = ItemRef(
  instanceId: 'i2',
  kind: MediaKind.series,
  remoteId: 1,
);
