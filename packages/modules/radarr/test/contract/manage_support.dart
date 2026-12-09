import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/radarr_module.dart';

import 'library_support.dart';

Result<ServiceResponse, HttpError> reply(String body, {int status = 200}) => Ok(
  ServiceResponse(
    statusCode: status,
    bytes: utf8.encode(body),
    headers: const {
      'content-type': ['application/json; charset=utf-8'],
    },
  ),
);

Result<ServiceResponse, HttpError> replyJson(
  Object? value, {
  int status = 200,
}) => reply(jsonEncode(value), status: status);

Map<String, Object?> manageObject(String name) =>
    fixture(name)! as Map<String, Object?>;

class ManageRadarr extends FakeRadarr {
  final routes = <String, Result<ServiceResponse, HttpError>>{
    'GET config/naming': jsonAnswer(namingFixture('7.0.3.10918', 'naming_on')),
  };

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    return down ??
        routes[asked(request)] ??
        failedAnswer(const NotFound(), status: 404);
  }
}

String asked(ServiceRequest request) =>
    '${request.method.name.toUpperCase()} '
    '${request.path.replaceFirst('api/v3/', '')}';

Object? sentBody(ServiceRequest request) =>
    jsonDecode(jsonEncode((request.body! as JsonBody).value));

class ManageHarness extends Harness {
  ManageHarness() : super(ManageRadarr());

  ManageRadarr get radarr => server as ManageRadarr;

  List<String> get sent => [
    for (final request in server.requests) asked(request),
  ];

  ReleaseProvider get releases =>
      RadarrModule().capability<ReleaseProvider>(context) ??
      (throw TestFailure('Radarr has no ReleaseProvider'));

  CommandProvider get commands =>
      RadarrModule().capability<CommandProvider>(context) ??
      (throw TestFailure('Radarr has no CommandProvider'));
}

const foreignRefs = <String, ItemRef>{
  'a series': ItemRef(
    instanceId: instanceId,
    kind: MediaKind.series,
    remoteId: 1,
  ),
  'a movie of another instance': ItemRef(
    instanceId: 'i2',
    kind: MediaKind.movie,
    remoteId: 1,
  ),
};

final foreignTargets = <String, MediaTarget>{
  for (final MapEntry(:key, :value) in foreignRefs.entries)
    key: MediaTarget(value),
  'a season': MediaTarget(movieRef(1), seasonNumber: 1),
};

const writeFailures = <(ServiceFailure, int?)>[
  (Unreachable(), null),
  (AuthFailed(), 401),
  (Forbidden(), 403),
  (NotFound(), 404),
  (Conflict(), 409),
  (Validation(['Example']), 400),
  (ServerError(), 500),
  (OutcomeUnknown(), null),
];
