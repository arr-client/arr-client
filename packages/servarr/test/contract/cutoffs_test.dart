import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servarr/servarr.dart';

import 'support.dart';

String? _recordedCutoff(JsonObject profile) {
  final cutoff = profile['cutoff'];
  for (final item in (profile['items']! as List<Object?>).cast<JsonObject>()) {
    final quality = item['quality'];
    if (quality is JsonObject && quality['id'] == cutoff) {
      return quality['name'] as String?;
    }
    if (quality == null && item['id'] == cutoff) return item['name'] as String?;
  }
  return null;
}

void main() {
  for (final service in services) {
    group('${service.name} quality cutoffs', () {
      test('are the name of the cutoff of each recorded profile, from one '
          'read', () async {
        final server = FakeServer.paths({
          'qualityprofile': service.fixture('qualityprofile'),
        });

        final cutoffs = await readQualityCutoffs(service.client(server));

        final profiles = service.list('qualityprofile');
        expect(cutoffs, {
          for (final profile in profiles)
            profile['id']! as int: _recordedCutoff(profile)!,
        });
        expect(cutoffs, isNotEmpty);
        expect(server.requests, hasLength(1));
        expect(server.requests.single.method, HttpMethod.get);
        expect(server.requests.single.path, 'api/v3/qualityprofile');
        expect(server.requests.single.query, isEmpty);
      });

      test('read a cutoff that is a group by the name of the group', () {
        final profile = service.list('qualityprofile').first;
        final items = (profile['items']! as List<Object?>).cast<JsonObject>();
        final group = items.firstWhere(
          (item) => item['quality'] == null && item['id'] != null,
        );

        final cutoffs = qualityCutoffsOf([
          {...profile, 'cutoff': group['id']},
        ]);

        expect(cutoffs, {profile['id']! as int: group['name']! as String});
      });

      test('leave out a profile with no cutoff or one it does not list', () {
        final profile = service.list('qualityprofile').first;

        expect(
          qualityCutoffsOf([
            {...profile, 'cutoff': null},
            {...profile, 'id': 99, 'cutoff': 424242},
            {...profile, 'id': 98, 'cutoff': 'Bluray'},
          ]),
          isEmpty,
        );
      });

      test('are none when the profiles cannot be read', () async {
        final server = FakeServer.paths(const {});

        expect(await readQualityCutoffs(service.client(server)), isEmpty);
        expect(server.requests, hasLength(1));
      });

      test('are none when the answer is not a list', () async {
        final server = FakeServer.paths({'qualityprofile': 'nothing'});

        expect(await readQualityCutoffs(service.client(server)), isEmpty);
      });
    });
  }
}
