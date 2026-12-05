import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'manage_support.dart';
import 'support.dart';

const _versions = ['4.0.0.748', '4.0.20.3014', '5.0.0.3041'];

String _fixture(String version, String name) =>
    File('test/fixtures/$version/$name.json').readAsStringSync();

List<Map<String, Object?>> _series(String version, String name) =>
    (jsonDecode(_fixture(version, name))! as List<Object?>)
        .cast<Map<String, Object?>>();

const _every = BulkEdit(
  monitored: false,
  monitorNewItems: MonitorNewItems.none,
  seriesType: SeriesType.anime,
  seasonFolder: false,
  qualityProfileId: 6,
  tagIds: {1},
  tagChange: TagChange.add,
);

const _sent = {
  'seriesIds': [1, 2],
  'monitored': false,
  'monitorNewItems': 'none',
  'seriesType': 'anime',
  'seasonFolder': false,
  'qualityProfileId': 6,
  'tags': [1],
  'applyTags': 'add',
};

void main() {
  for (final version in _versions) {
    group('Sonarr $version series editor', () {
      test('accepts the recorded request and reads the answer', () async {
        final recorded = _series(version, 'editor_accepted');
        final harness = ManageHarness()
          ..sonarr.writeAnswer = FakeSonarr.body(
            _fixture(version, 'editor_accepted'),
            status: 202,
            write: true,
          );

        await ok(
          harness.library.bulkEdit([seriesRef(1), seriesRef(2)], _every),
        );

        final request = harness.sonarr.requests.single;
        expect(request.method, HttpMethod.put);
        expect(request.path, 'api/v3/series/editor');
        expect(sentBody(request), _sent);
        expect([for (final series in recorded) series['id']], [1, 2]);
        for (final series in recorded) {
          expect(series['seriesType'], 'anime');
          expect(series['seasonFolder'], false);
          expect(series['monitorNewItems'], 'none');
        }
      });

      test('leaves the fields not sent as the server had them', () {
        final accepted = _series(version, 'editor_tags_accepted');

        for (final series in accepted) {
          expect(series['tags'], [1]);
          expect(series['seriesType'], 'anime');
          expect(series['seasonFolder'], false);
          expect(series['monitorNewItems'], 'none');
          expect(series['qualityProfileId'], 1);
          expect(series['path'], startsWith('/data/tv/'));
        }
      });

      test('sends nothing of a path with any recorded edit', () async {
        for (final changes in [
          _every,
          const BulkEdit(tagIds: {}, tagChange: TagChange.replace),
          const BulkEdit(seasonFolder: true),
        ]) {
          final harness = ManageHarness()
            ..sonarr.writeAnswer = FakeSonarr.body(
              _fixture(version, 'editor_accepted'),
              status: 202,
              write: true,
            );

          await ok(harness.library.bulkEdit([seriesRef(1)], changes));

          final body = sentBody(harness.sonarr.requests.single)! as Map;
          expect(body.keys, isNot(contains('rootFolderPath')));
          expect(body.keys, isNot(contains('moveFiles')));
          expect(body.keys, isNot(contains('path')));
        }
      });

      for (final (name, status, fixture, expected) in [
        ('a series that is gone', 500, 'editor_unknown_id', ServerError),
        ('a refused series type', 400, 'editor_refused_type', Validation),
        ('a refused tag change', 400, 'editor_refused_apply_tags', Validation),
      ]) {
        test('reports $name once and sends one request', () async {
          final harness = ManageHarness()
            ..sonarr.writeAnswer = FakeSonarr.body(
              _fixture(version, fixture),
              status: status,
              write: true,
            );

          final failure = await failureOf(
            harness.library.bulkEdit([seriesRef(1), seriesRef(2)], _every),
          );

          expect(failure.runtimeType, expected);
          expect(harness.asked, [line(HttpMethod.put, 'series/editor')]);
        });
      }

      test('reads the empty answer to no series as the recorded one', () {
        expect(jsonDecode(_fixture(version, 'editor_empty')), isEmpty);
      });
    });
  }
}
