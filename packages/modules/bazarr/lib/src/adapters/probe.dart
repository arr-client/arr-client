import 'dart:convert';

import 'package:core/core.dart';

import '../api/bazarr_api.dart';

const minimumVersion = '1.5';

const testedVersion = '1.6.2';

final _versionPattern = RegExp(r'^(\d{1,9}(?:\.\d{1,9})+)(?:-[0-9A-Za-z.]+)?$');

ServiceResult<ProbeResult> probeBazarr(ServiceHttpClient http) async {
  final answer = await http.send(
    ServiceRequest(HttpMethod.get, 'api/system/status'),
  );
  return switch (answer) {
    Ok(:final value) => _readStatus(value.text),
    Err(:final error) when error.failure is NotFound => const Err(
      WrongService(),
    ),
    Err(:final error) => Err(error.failure),
  };
}

Result<ProbeResult, ServiceFailure> _readStatus(String text) {
  if (isWebPage(text)) return const Err(ProxyInterception());

  final Object? body;
  try {
    body = jsonDecode(text);
  } on FormatException {
    return const Err(MalformedResponse());
  }
  final status = body is JsonObject ? body['data'] : null;
  if (status is! JsonObject || !status.containsKey('bazarr_version')) {
    return const Err(WrongService());
  }

  final version = status['bazarr_version'];
  final numbers = version is String
      ? _versionPattern.firstMatch(version)?.group(1)
      : null;
  if (version is! String || numbers == null) {
    return const Err(MalformedResponse());
  }
  if (_compareVersions(numbers, minimumVersion) < 0) {
    return Err(UnsupportedVersion(version: version, minimum: minimumVersion));
  }
  return Ok(
    ProbeResult(
      product: 'Bazarr',
      version: version,
      newerThanTested: _compareVersions(numbers, testedVersion) > 0,
    ),
  );
}

int _compareVersions(String a, String b) {
  final left = a.split('.').map(int.parse).toList();
  final right = b.split('.').map(int.parse).toList();
  for (var i = 0; i < left.length || i < right.length; i++) {
    final order = (i < left.length ? left[i] : 0).compareTo(
      i < right.length ? right[i] : 0,
    );
    if (order != 0) return order;
  }
  return 0;
}
