import 'package:arr_client/app/platform/local_network_asker.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

class _Permission implements LocalNetworkPermission {
  _Permission(this.states);

  final Map<String, LocalNetworkPermissionState> states;
  var answerToRequest = LocalNetworkPermissionState.granted;
  final asked = <String>[];
  final requested = <String>[];
  Exception? failure;

  @override
  Future<LocalNetworkPermissionState> status(String host) async {
    asked.add(host);
    if (failure case final failure?) throw failure;
    return states[host] ?? LocalNetworkPermissionState.notRequired;
  }

  @override
  Future<LocalNetworkPermissionState> request(String host) async {
    requested.add(host);
    return answerToRequest;
  }
}

Instance _instance(String url) {
  final now = DateTime.utc(2026);
  return Instance(
    id: url,
    profileId: 'p',
    name: url,
    serviceType: 'films',
    url: Uri.parse(url),
    authKind: AuthKind.apiKey,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  const denied = LocalNetworkPermissionState.denied;

  late DiagnosticLog log;
  var explained = 0;
  var answer = true;

  Future<bool> explain() async {
    explained++;
    return answer;
  }

  setUp(() {
    log = DiagnosticLog();
    explained = 0;
    answer = true;
  });

  test('explains, then asks, once for a denied local host', () async {
    final permission = _Permission({'192.168.1.5': denied});
    final asker = LocalNetworkAsker(permission: permission, log: log);

    await asker.ensure([_instance('http://192.168.1.5:8989')], explain);
    await asker.ensure([_instance('http://192.168.1.5:8989')], explain);

    expect(explained, 1);
    expect(permission.requested, ['192.168.1.5']);
    expect(asker.settled, isTrue);
  });

  test('says so when the system still denies after the request', () async {
    final permission = _Permission({'192.168.1.5': denied})
      ..answerToRequest = denied;
    final asker = LocalNetworkAsker(permission: permission, log: log);
    var told = 0;

    await asker.ensure([_instance('http://192.168.1.5')], explain, () async {
      told++;
    });

    expect(told, 1);
  });

  test('says nothing more after the request is granted', () async {
    final permission = _Permission({'192.168.1.5': denied});
    final asker = LocalNetworkAsker(permission: permission, log: log);
    var told = 0;

    await asker.ensure([_instance('http://192.168.1.5')], explain, () async {
      told++;
    });

    expect(told, 0);
  });

  test('says nothing more when the explanation was cancelled', () async {
    answer = false;
    final permission = _Permission({'192.168.1.5': denied})
      ..answerToRequest = denied;
    final asker = LocalNetworkAsker(permission: permission, log: log);
    var told = 0;

    await asker.ensure([_instance('http://192.168.1.5')], explain, () async {
      told++;
    });

    expect(told, 0);
  });

  test('asks once for several hosts', () async {
    final permission = _Permission({'nas.local': denied, '10.0.0.2': denied});
    final asker = LocalNetworkAsker(permission: permission, log: log);

    await asker.ensure([
      _instance('http://nas.local'),
      _instance('http://10.0.0.2'),
    ], explain);

    expect(explained, 1);
    expect(permission.requested, hasLength(1));
  });

  test('does not ask when nothing is denied', () async {
    final permission = _Permission({
      '192.168.1.5': LocalNetworkPermissionState.granted,
    });
    final asker = LocalNetworkAsker(permission: permission, log: log);

    await asker.ensure([
      _instance('http://192.168.1.5'),
      _instance('https://media.example.org'),
    ], explain);

    expect(explained, 0);
    expect(permission.requested, isEmpty);
    expect(asker.settled, isFalse);
  });

  test('asks later when a denied host appears', () async {
    final permission = _Permission({'192.168.1.9': denied});
    final asker = LocalNetworkAsker(permission: permission, log: log);

    await asker.ensure([_instance('https://media.example.org')], explain);
    await asker.ensure([_instance('http://192.168.1.9')], explain);

    expect(explained, 1);
    expect(permission.requested, ['192.168.1.9']);
  });

  test('a refusal of the explanation is not asked again', () async {
    answer = false;
    final permission = _Permission({'192.168.1.5': denied});
    final asker = LocalNetworkAsker(permission: permission, log: log);

    await asker.ensure([_instance('http://192.168.1.5')], explain);
    await asker.ensure([_instance('http://192.168.1.5')], explain);

    expect(explained, 1);
    expect(permission.requested, isEmpty);
  });

  test('does nothing for no services', () async {
    final permission = _Permission({});
    final asker = LocalNetworkAsker(permission: permission, log: log);

    await asker.ensure(const [], explain);

    expect(permission.asked, isEmpty);
    expect(explained, 0);
  });

  test('an unreadable permission is logged and skipped', () async {
    final permission = _Permission({})..failure = const FormatException('x');
    final asker = LocalNetworkAsker(permission: permission, log: log);

    await asker.ensure([_instance('http://192.168.1.5')], explain);

    expect(explained, 0);
    expect(asker.settled, isFalse);
    expect(log.entries.single.message, contains('FormatException'));
  });

  test('overlapping calls ask once', () async {
    final permission = _Permission({'192.168.1.5': denied});
    final asker = LocalNetworkAsker(permission: permission, log: log);

    await Future.wait([
      asker.ensure([_instance('http://192.168.1.5')], explain),
      asker.ensure([_instance('http://192.168.1.5')], explain),
    ]);

    expect(explained, 1);
  });
}
