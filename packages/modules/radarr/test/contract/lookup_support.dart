import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/radarr_module.dart';

import 'library_support.dart';

const bunnyTmdbId = 10378;

const lookupPath = 'api/v3/movie/lookup';
const addPath = 'api/v3/movie';

const otherFolder = <String, Object?>{
  'id': 2,
  'path': '/redacted/other',
  'accessible': true,
  'freeSpace': 1000,
  'unmappedFolders': <Object>[],
};

ServiceResponse _jsonResponse(int status, String body) => ServiceResponse(
  statusCode: status,
  bytes: utf8.encode(body),
  headers: const {
    'content-type': ['application/json; charset=utf-8'],
  },
);

Result<ServiceResponse, HttpError> rejected(Object? body) => Err(
  HttpError(
    Validation([
      if (body is List<Object?>)
        for (final entry in body)
          if (entry case {'errorMessage': final String message}) message,
    ]),
    response: _jsonResponse(400, jsonEncode(body)),
  ),
);

class LookupRadarr extends FakeRadarr {
  final found = <String, List<Map<String, Object?>>>{
    'big buck bunny': records(fixture('lookup_term')),
    'bunny': records(fixture('lookup_new')),
  };

  final held = <int>{};

  List<Map<String, Object?>> folders = [
    ...records(fixture('rootfolder')),
    {...otherFolder},
  ];

  Result<ServiceResponse, HttpError>? addAnswer;

  final posted = <Map<String, Object?>>[];

  List<String> get terms => [
    for (final request in requests)
      if (request.path == lookupPath) request.query['term']!.single,
  ];

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final answer = switch ((request.method, request.path)) {
      (HttpMethod.post, addPath) => () => _add(request),
      (HttpMethod.get, lookupPath) => () => jsonAnswer(
        _find(request.query['term']!.single),
      ),
      (HttpMethod.get, 'api/v3/rootfolder') => () => jsonAnswer(folders),
      _ => null,
    };
    if (answer == null) return super.send(request);
    requests.add(request);
    return down ?? answers[request.path] ?? answer();
  }

  List<Map<String, Object?>> _find(String term) =>
      found[term] ??
      (term == 'tmdb:$bunnyTmdbId'
          ? records(
              fixture(
                held.contains(bunnyTmdbId) ? 'lookup_existing' : 'lookup_new',
              ),
            )
          : []);

  Result<ServiceResponse, HttpError> _add(ServiceRequest request) {
    final body = jsonDecode(
      jsonEncode((request.body! as JsonBody).value),
    ) as Map<String, Object?>;
    posted.add(body);
    if (addAnswer case final answer?) return answer;
    if (!held.add(body['tmdbId']! as int)) {
      return rejected(fixture('add_exists'));
    }
    return Ok(_jsonResponse(201, jsonEncode(fixture('add_movie'))));
  }
}

class LookupHarness extends Harness {
  LookupHarness() : super(LookupRadarr());

  LookupRadarr get radarr => server as LookupRadarr;

  LookupProvider get lookup =>
      RadarrModule().capability<LookupProvider>(context) ??
      (throw TestFailure('Radarr has no LookupProvider'));
}
