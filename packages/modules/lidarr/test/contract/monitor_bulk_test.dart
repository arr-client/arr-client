import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _versions = ['2.0.7.3849', '3.1.6.5079'];

class _RecordedBulk extends FakeLidarr {
  _RecordedBulk(this.version) {
    overrides['artist/1'] = recorded('artist_monitored_before_bulk');
    overrides['artist/2'] = recorded('artist_unmonitored_before_bulk');
  }

  final String version;

  Result<ServiceResponse, HttpError> recorded(String name) => FakeLidarr.body(
    File('test/fixtures/$version/$name.json').readAsStringSync(),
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
      final option = (body['monitoringOptions']! as Map)['monitor'];
      for (final element in body['artist']! as List<Object?>) {
        final artist = element! as Map;
        if (option != 'none' && artist['monitored'] == true) {
          overrides['artist/${artist['id']}'] = recorded(
            artist['id'] == 1
                ? 'artist_monitored_after_bulk'
                : 'artist_unmonitored_after_bulk',
          );
        }
      }
    }
    return super.send(request);
  }
}

Future<bool> _monitored(Harness harness, int id) async =>
    (await ok(harness.library.item(artistRef(id)))).monitored;

void main() {
  for (final version in _versions) {
    group('on Lidarr $version', () {
      late _RecordedBulk server;
      late Harness harness;

      setUp(() {
        server = _RecordedBulk(version);
        harness = Harness(server: server, version: version);
      });

      test('the recordings hold what Lidarr did', () {
        final unmonitored = server.fixture('artist_unmonitored_before_bulk')!;
        expect((unmonitored as Map)['monitored'], isFalse);
        for (final name in [
          'artist_monitored_before_bulk',
          'artist_unmonitored_after_bulk',
          'artist_monitored_after_bulk',
        ]) {
          expect(
            (server.fixture(name)! as Map)['monitored'],
            isTrue,
            reason: name,
          );
        }
      });

      test('a monitor option for a selection monitors every artist', () async {
        expect(await _monitored(harness, 1), isTrue);
        expect(await _monitored(harness, 2), isFalse);

        await ok(
          (harness.library as LibraryBulk).bulkMonitoring([
            artistRef(1),
            artistRef(2),
          ], 'all'),
        );

        expect(sentBody(server.writes.last), {
          'artist': [
            {'id': 1, 'monitored': true},
            {'id': 2, 'monitored': true},
          ],
          'monitoringOptions': {'monitor': 'all'},
        });
        expect(await _monitored(harness, 1), isTrue);
        expect(await _monitored(harness, 2), isTrue);
      });

      test('None does not ask for any artist to be monitored', () async {
        await ok(
          (harness.library as LibraryBulk).bulkMonitoring([
            artistRef(1),
            artistRef(2),
          ], 'none'),
        );

        expect(sentBody(server.writes.single), {
          'artist': [
            {'id': 1},
            {'id': 2},
          ],
          'monitoringOptions': {'monitor': 'none'},
        });
        expect(await _monitored(harness, 2), isFalse);
      });
    });
  }
}
