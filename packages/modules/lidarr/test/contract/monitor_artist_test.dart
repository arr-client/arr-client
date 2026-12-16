import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _versions = ['2.0.7.3849', '3.1.6.5079'];

class _RecordedStudio extends FakeLidarr {
  _RecordedStudio(this.version);

  final String version;

  Result<ServiceResponse, HttpError> recorded(
    String name, {
    int status = 200,
    bool write = false,
  }) => FakeLidarr.body(
    File('test/fixtures/$version/$name.json').readAsStringSync(),
    status: status,
    write: write,
  );

  Object? fixture(String name) =>
      jsonDecode(File('test/fixtures/$version/$name.json').readAsStringSync());

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (request.method == HttpMethod.post &&
        request.path == 'api/v1/albumstudio') {
      final body = sentBody(request)! as Map<String, Object?>;
      final artist = (body['artist']! as List<Object?>).single! as Map;
      final option = (body['monitoringOptions']! as Map)['monitor'];
      overrides['artist/1'] = recorded(switch ((option, artist['monitored'])) {
        ('none', _) => 'artist_after_none',
        (_, true) => 'artist_after_monitoring_all',
        _ => 'artist_after_none_then_all',
      });
    }
    return super.send(request);
  }
}

Future<bool> _monitored(Harness harness) async {
  final item = await ok(harness.library.item(artistRef(1)));
  return item.monitored;
}

void main() {
  for (final version in _versions) {
    group('on Lidarr $version', () {
      late _RecordedStudio server;
      late Harness harness;

      setUp(() {
        server = _RecordedStudio(version);
        harness = Harness(server: server, version: version);
      });

      test('the recordings hold what Lidarr did', () {
        expect(
          (server.fixture('artist_after_none')! as Map)['monitored'],
          isFalse,
        );
        expect(
          (server.fixture('artist_after_none_then_all')! as Map)['monitored'],
          isFalse,
        );
        expect(
          (server.fixture('artist_after_monitoring_all')! as Map)['monitored'],
          isTrue,
        );
        expect(
          (server.fixture('albumstudio_refused_monitored')! as Map)['status'],
          400,
        );
      });

      test('an option after None monitors the artist again', () async {
        await ok(harness.library.applyMonitorOption(artistRef(1), 'none'));
        expect(await _monitored(harness), isFalse);

        await ok(harness.library.applyMonitorOption(artistRef(1), 'all'));

        expect(sentBody(server.writes.last), {
          'artist': [
            {'id': 1, 'monitored': true},
          ],
          'monitoringOptions': {'monitor': 'all'},
        });
        expect(await _monitored(harness), isTrue);
      });

      test('None does not ask for the artist to be monitored', () async {
        await ok(harness.library.applyMonitorOption(artistRef(1), 'none'));

        expect(sentBody(server.writes.single), {
          'artist': [
            {'id': 1},
          ],
          'monitoringOptions': {'monitor': 'none'},
        });
        expect(await _monitored(harness), isFalse);
      });

      test('a refused field is a refusal', () async {
        server.writeAnswer = server.recorded(
          'albumstudio_refused_monitored',
          status: 400,
          write: true,
        );

        expect(
          await failureOf(
            harness.library.applyMonitorOption(artistRef(1), 'all'),
          ),
          isA<Validation>(),
        );
      });
    });
  }
}
