import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prowlarr/src/l10n/generated/prowlarr_localizations.dart';
import 'package:prowlarr/src/screens/grab_result.dart';

import 'support.dart';

class _Permission implements LocalNetworkPermission {
  @override
  Future<LocalNetworkPermissionState> status(String host) async =>
      LocalNetworkPermissionState.notRequired;

  @override
  Future<LocalNetworkPermissionState> request(String host) async =>
      LocalNetworkPermissionState.notRequired;
}

Future<(Harness, Release, List<String>)> _serving(
  int status,
  String body,
) async {
  final posts = <String>[];
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(() => server.close(force: true));
  server.listen((request) async {
    await utf8.decoder.bind(request).join();
    if (request.method == 'POST') posts.add(request.uri.path);
    request.response.statusCode = request.method == 'GET' ? 200 : status;
    request.response.headers.contentType = ContentType.json;
    request.response.write(
      request.method == 'GET'
          ? File('test/fixtures/3.1.0.5799/search.json').readAsStringSync()
          : body,
    );
    await request.response.close();
  });
  final client = InstanceHttpClient(
    settings: () async => ConnectionSettings(
      url: Uri.parse('http://127.0.0.1:${server.port}'),
      authKind: AuthKind.apiKey,
      credential: const Credential(apiKey: 'zq-key'),
    ),
    apiKeyHeader: const ApiKeyHeader('X-Api-Key'),
    log: DiagnosticLog(),
    localNetwork: _Permission(),
  );
  addTearDown(client.close);
  final harness = Harness(wire: client);
  final release = (await succeed(harness.indexers.search('a'))).first;
  return (harness, release, posts);
}

void main() {
  final strings = lookupProwlarrLocalizations(const Locale('en'));

  for (final (body, shown) in [
    (
      jsonEncode(fixture('grab_client_rejected')),
      'The download client rejected it: QBittorrent rejected the torrent file '
          'due to a conflict',
    ),
    (jsonEncode(fixture('grab_indexer_failed')), strings.grabIndexerFailed),
    (
      jsonEncode({'message': 'odd http://tracker.test/x?apikey=zq-key'}),
      'Prowlarr refused the grab: odd',
    ),
    ('', strings.grabRefusedBare),
  ]) {
    test('words the 409 body "$body" through the client', () async {
      final (harness, release, posts) = await _serving(409, body);

      final failure = await failureOf(harness.indexers.grab(release));

      expect(failure, isA<Conflict>());
      final text = grabConflictText(strings, (failure as Conflict).messages);
      expect(text, startsWith(shown));
      expect(text, isNot(contains('zq-key')));
      expect(text, isNot(contains('tracker.test')));
      expect(posts, hasLength(1));
    });
  }

  for (final recording in const [
    'grab_client_refused',
    'grab_client_unreachable',
    'grab_no_client',
  ]) {
    test('passes on the recorded 500 $recording and sends once', () async {
      final (harness, release, posts) = await _serving(
        500,
        jsonEncode(fixture(recording)),
      );

      final failure = await failureOf(harness.indexers.grab(release));

      expect(failure, isA<ServerError>());
      expect((failure as ServerError).statusCode, 500);
      expect(posts, hasLength(1));
    });
  }
}
