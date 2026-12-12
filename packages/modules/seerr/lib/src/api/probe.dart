library;

import 'package:core/core.dart';

import 'permissions.dart';
import 'refusals.dart';
import 'seerr_api.dart';

final _release = RegExp(r'^(\d{1,9}(?:\.\d{1,9}){2})(?:[-+][0-9A-Za-z.+-]*)?$');

final _development = RegExp(r'^develop-[0-9a-f]{7,40}$');

typedef _Product = ({String name, String minimum, String tested});

const _Product _overseerr = (
  name: 'Overseerr',
  minimum: '1.34',
  tested: '1.35.0',
);
const _Product _jellyseerr = (
  name: 'Jellyseerr',
  minimum: '2.0',
  tested: '2.7.3',
);

String seerrMinimum(String version, String fallback) {
  final numbers = releaseNumbers(version);
  if (numbers == null) return fallback;
  return switch (int.parse(numbers.split('.').first)) {
    0 || 1 => _overseerr.minimum,
    2 => _jellyseerr.minimum,
    _ => fallback,
  };
}

Future<Result<ServiceResponse, HttpError>> _readStatus(SeerrApi api) async {
  final quiet = await api.read(
    'status',
    query: const {
      'checkUpdateAvailable': ['false'],
    },
  );
  if (quiet case Err(error: HttpError(failure: Validation()))) {
    return api.read('status');
  }
  return quiet;
}

String? releaseNumbers(String version) => _release.firstMatch(version)?[1];

ServiceResult<ProbeResult> probeSeerr(
  InstanceContext context, {
  required String product,
  required String minimumVersion,
  required String testedVersion,
}) async {
  final api = SeerrApi(context);

  final String version;
  switch (await _readStatus(api)) {
    case Err(error: HttpError(failure: NotFound())):
      return const Err(WrongService());
    case Err(:final error):
      return Err(error.failure);
    case Ok(:final value):
      final found = jsonObjectOf(value)?['version'];
      if (found is! String) return const Err(WrongService());
      version = found;
  }

  final numbers = releaseNumbers(version);
  if (numbers == null && !_development.hasMatch(version)) {
    return const Err(WrongService());
  }
  var detected = (
    name: product,
    minimum: minimumVersion,
    tested: testedVersion,
  );
  var newer = true;
  if (numbers != null) {
    detected = switch (int.parse(numbers.split('.').first)) {
      0 || 1 => _overseerr,
      2 => _jellyseerr,
      _ => detected,
    };
    if (compareVersions(numbers, detected.minimum) < 0) {
      return Err(
        UnsupportedVersion(version: version, minimum: detected.minimum),
      );
    }
    newer = compareVersions(numbers, detected.tested) > 0;
  }

  final Map<String, Object?> me;
  switch (await api.readObject('auth/me')) {
    case Err(error: Forbidden())
        when context.instance.authKind != AuthKind.apiKey:
      return Err(context.instance.authFailure);
    case Err(:final error):
      return Err(error);
    case Ok(:final value):
      me = value;
  }
  final bits = me['permissions'];
  if (bits is! int) return const Err(MalformedResponse());

  final Map<String, Object?> settings;
  switch (await api.readObject('settings/public')) {
    case Err(:final error):
      return Err(error);
    case Ok(:final value):
      settings = value;
  }
  if (numbers == null && !settings.containsKey('mediaServerType')) {
    detected = _overseerr;
  }

  return Ok(
    ProbeResult(
      product: detected.name,
      version: version,
      newerThanTested: newer,
      session: SessionInfo(
        permissions: permissionsOf(
          bits,
          movie4k: settings['movie4kEnabled'] == true,
          series4k: settings['series4kEnabled'] == true,
        ),
      ),
    ),
  );
}

int compareVersions(String a, String b) {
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
