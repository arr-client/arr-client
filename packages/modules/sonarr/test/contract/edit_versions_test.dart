import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'manage_support.dart';
import 'support.dart';

const _versions = ['4.0.0.748', '4.0.20.3014', '5.0.0.3041'];

List<Map<String, Object?>> _recorded(String version) =>
    (jsonDecode(File('test/fixtures/$version/series.json').readAsStringSync())!
            as List<Object?>)
        .cast<Map<String, Object?>>();

class _VersionServer extends FakeSonarr {
  _VersionServer(this.recorded);

  final List<Map<String, Object?>> recorded;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final one = RegExp(r'^api/v3/series/(\d+)$').firstMatch(request.path);
    if (one == null) return super.send(request);
    requests.add(request);
    return switch (request.method) {
      HttpMethod.get => FakeSonarr.body(
        jsonEncode(recorded.singleWhere((s) => s['id'] == int.parse(one[1]!))),
      ),
      _ => FakeSonarr.body('{}', status: 202, write: true),
    };
  }
}

Object? _sent(ServiceRequest request) =>
    jsonDecode(jsonEncode((request.body! as JsonBody).value));

void main() {
  for (final version in _versions) {
    group('Sonarr $version', () {
      final recorded = _recorded(version);

      for (final raw in recorded) {
        final id = raw['id']! as int;
        final label = 'series $id (${raw['seriesType']})';

        test('reads the fields of the edit of $label as recorded', () async {
          final harness = Harness(server: _VersionServer(recorded));

          final item = await ok(harness.library.item(seriesRef(id))) as Series;

          expect(item.monitored, raw['monitored']);
          expect(item.seriesType.name, raw['seriesType']);
          expect(item.seasonFolder, raw['seasonFolder']);
          expect(item.monitorNewItems.wire, raw['monitorNewItems']);
          expect(item.qualityProfileId, raw['qualityProfileId']);
          expect(item.tagIds, (raw['tags']! as List<Object?>).toSet());
          expect(item.path, raw['path']);
          final statistics = raw['statistics']! as Map<String, Object?>;
          expect(item.episodeFileCount, statistics['episodeFileCount']);
          expect(item.sizeOnDisk, statistics['sizeOnDisk']);
        });

        final changes = <String, (ItemEdit, Map<String, Object?>)>{
          'monitored': (
            ItemEdit(monitored: raw['monitored'] != true),
            {'monitored': raw['monitored'] != true},
          ),
          'monitor new seasons': (
            ItemEdit(
              monitorNewItems: raw['monitorNewItems'] == 'all'
                  ? MonitorNewItems.none
                  : MonitorNewItems.all,
            ),
            {
              'monitorNewItems': raw['monitorNewItems'] == 'all'
                  ? 'none'
                  : 'all',
            },
          ),
          'series type': (
            ItemEdit(
              seriesType: raw['seriesType'] == 'anime'
                  ? SeriesType.standard
                  : SeriesType.anime,
            ),
            {'seriesType': raw['seriesType'] == 'anime' ? 'standard' : 'anime'},
          ),
          'season folders': (
            ItemEdit(seasonFolder: raw['seasonFolder'] != true),
            {'seasonFolder': raw['seasonFolder'] != true},
          ),
          'quality profile': (
            ItemEdit(qualityProfileId: (raw['qualityProfileId']! as int) + 1),
            {'qualityProfileId': (raw['qualityProfileId']! as int) + 1},
          ),
          'tags': (
            ItemEdit(tagIds: {7, 9}),
            {
              'tags': [7, 9],
            },
          ),
        };

        for (final MapEntry(key: name, value: (edit, changed))
            in changes.entries) {
          test('an edit of $name of $label sends the whole series '
              'with that alone changed', () async {
            final server = _VersionServer(recorded);
            final harness = Harness(server: server);

            await ok(harness.library.edit(seriesRef(id), edit));

            final put = server.requests.singleWhere(
              (request) => request.method == HttpMethod.put,
            );
            expect(put.path, 'api/v3/series/$id');
            expect(put.query, isEmpty);
            expect(_sent(put), {...raw, ...changed});
            expect((_sent(put)! as Map<String, Object?>)['path'], raw['path']);
            expect(
              (_sent(put)! as Map<String, Object?>).containsKey('moveFiles'),
              isFalse,
            );
          });
        }

        test('an edit of nothing in $label sends nothing', () async {
          final server = _VersionServer(recorded);
          final harness = Harness(server: server);

          await ok(harness.library.edit(seriesRef(id), const ItemEdit()));

          expect(server.requests, isEmpty);
        });

        for (final (files, exclusion) in [(false, false), (true, true)]) {
          test('deleting $label states deleteFiles=$files and '
              'addImportListExclusion=$exclusion', () async {
            final server = _VersionServer(recorded);
            final harness = Harness(server: server);

            await ok(
              harness.library.delete(
                seriesRef(id),
                deleteFiles: files,
                addImportExclusion: exclusion,
              ),
            );

            final request = server.requests.single;
            expect(request.method, HttpMethod.delete);
            expect(request.path, 'api/v3/series/$id');
            expect(request.query, {
              'deleteFiles': ['$files'],
              'addImportListExclusion': ['$exclusion'],
            });
            expect(request.body, isNull);
          });
        }
      }
    });
  }

  group('the path goes back byte for byte', () {
    for (final version in _versions) {
      for (final path in [
        '/tv/My Show/',
        '/tv/Élan ☃',
        r'D:\TV\Show',
        r'D:\TV\Show\',
        '/TV/UPPER/',
        ' /tv/padded ',
      ]) {
        test('$version, $path', () async {
          final raw = {
            ..._recorded(version).first,
            'path': path,
            'someFutureKey': {
              'list': [1, null, 'kept'],
            },
            'someFutureNull': null,
          };
          final server = _VersionServer([raw]);
          final harness = Harness(server: server);

          await ok(
            harness.library.edit(
              seriesRef(raw['id']! as int),
              const ItemEdit(monitored: false),
            ),
          );

          final put = server.requests.singleWhere(
            (request) => request.method == HttpMethod.put,
          );
          expect(_sent(put), {...raw, 'monitored': false});
          expect((_sent(put)! as Map<String, Object?>)['path'], path);
        });
      }
    }
  });

  group('a refused write shows the text of the server', () {
    for (final (status, body, expected) in [
      (400, '{"message":"Series path is invalid"}', isA<Validation>()),
      (
        400,
        '[{"errorMessage":"Quality profile does not exist"}]',
        isA<Validation>(),
      ),
      (409, '{"message":"Series is being moved"}', isA<Conflict>()),
    ]) {
      test('$status $body', () async {
        final harness = ManageHarness()
          ..sonarr.item = record('manage_series')
          ..sonarr.writeAnswer = FakeSonarr.body(
            body,
            status: status,
            write: true,
          );

        final failure = await failureOf(
          harness.library.edit(seriesRef(1), const ItemEdit(monitored: false)),
        );

        expect(failure, expected);
        final said = switch (failure) {
          Validation(:final messages) || Conflict(:final messages) => messages,
          _ => const <String>[],
        };
        expect(said, hasLength(1));
        expect(harness.asked, [
          line(HttpMethod.get, 'series/1'),
          line(HttpMethod.put, 'series/1'),
        ]);
      });
    }
  });
}
