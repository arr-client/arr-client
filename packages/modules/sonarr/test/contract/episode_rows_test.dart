import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sonarr/src/models/episode_record.dart';
import 'package:sonarr/src/models/media_record.dart';

import 'support.dart';

const _versions = ['4.0.0.748', '4.0.20.3014', '5.0.0.3041'];

const _episodeFiles = {
  '4.0.0.748': ['episode_1', 'episode_5'],
  '4.0.20.3014': ['episode_1', 'episode_4'],
  '5.0.0.3041': ['episode_1', 'episode_5'],
};

const _fileFixtures = {
  '4.0.0.748': 'episodefile_5',
  '4.0.20.3014': 'episodefile_1',
  '5.0.0.3041': 'episodefile_5',
};

List<Map<String, Object?>> _records(String version, String name) => (jsonDecode(
  File('test/fixtures/$version/$name.json').readAsStringSync(),
) as List<Object?>).cast<Map<String, Object?>>();

Episode _read(Map<String, Object?> record, {bool? scene}) => readEpisode(
  record,
  ref: episodeRef(record['id']! as int),
  series: seriesRef(record['seriesId']! as int),
  seriesTitle: 'S',
  state: ItemState.missing,
  usesSceneNumbering: scene,
);

const _finales = {
  'midseason': CalendarMarker.midseasonFinale,
  'season': CalendarMarker.seasonFinale,
  'series': CalendarMarker.seriesFinale,
};

void main() {
  for (final version in _versions) {
    group('Sonarr $version', () {
      final records = [
        for (final name in _episodeFiles[version]!) ..._records(version, name),
      ];

      test(
        'every episode keeps its runtime, its grabbed flag and its markers',
        () {
          expect(records, isNotEmpty);
          for (final record in records) {
            final episode = _read(record);

            expect(episode.runtime, switch (record['runtime']) {
              final int minutes when minutes > 0 => Duration(minutes: minutes),
              _ => null,
            });
            expect(episode.grabbed, record['grabbed'] == true);
            expect(
              episode.markers.contains(
                CalendarMarker.sceneNumberingNotVerified,
              ),
              record['unverifiedSceneNumbering'] == true,
            );
            expect(
              episode.markers.contains(CalendarMarker.special),
              record['seasonNumber'] == 0 || record['episodeNumber'] == 0,
            );
          }
        },
      );

      test('a finale type is a finale marker, and none is no marker', () {
        var typed = 0;
        for (final record in records) {
          final episode = _read(record);
          final finale = _finales[record['finaleType']];
          typed += finale == null ? 0 : 1;

          expect(episode.markers.where(_finales.values.contains), [
            ?finale,
          ], reason: '${record['id']}');
        }
        if (version != '4.0.20.3014') expect(typed, isPositive);
      });

      test('the first episode of a season is a premiere', () {
        for (final record in records) {
          final episode = _read(record);
          final first =
              record['episodeNumber'] == 1 &&
              (record['seasonNumber']! as int) > 0;

          expect(
            episode.markers.any((marker) => marker.isPremiere),
            first,
            reason: '${record['id']}',
          );
          if (first) {
            expect(
              episode.markers.contains(
                record['seasonNumber'] == 1
                    ? CalendarMarker.seriesPremiere
                    : CalendarMarker.seasonPremiere,
              ),
              isTrue,
            );
          }
        }
      });

      test('an episode file keeps its group, path, formats and cutoff', () {
        final raw = _records(version, _fileFixtures[version]!).first;

        final file = readFile(raw);

        expect(file.releaseGroup, raw['releaseGroup']);
        expect(file.relativePath, raw['relativePath']);
        expect(file.customFormatScore, raw['customFormatScore']);
        expect(file.customFormats, isEmpty);
        expect(file.qualityCutoffNotMet, raw['qualityCutoffNotMet']);
        expect(file.size, raw['size']);
      });

      test('a file below the cutoff marks its episode', () {
        final raw = _records(version, _fileFixtures[version]!).first;
        final record = {
          ...records.firstWhere((r) => r['hasFile'] == true),
          'episodeFile': {...raw, 'qualityCutoffNotMet': true},
        };
        final met = {
          ...record,
          'episodeFile': {...raw, 'qualityCutoffNotMet': false},
        };

        expect(_read(record).markers, contains(CalendarMarker.cutoffNotMet));
        expect(_read(record).file!.qualityCutoffNotMet, isTrue);
        expect(
          _read(met).markers,
          isNot(contains(CalendarMarker.cutoffNotMet)),
        );
      });

      test('scene numbers are read when Sonarr gives them', () {
        final record = {
          ...records.first,
          'sceneSeasonNumber': 2,
          'sceneEpisodeNumber': 5,
          'unverifiedSceneNumbering': true,
        };

        final episode = _read(record, scene: true);

        expect(episode.sceneSeasonNumber, 2);
        expect(episode.sceneEpisodeNumber, 5);
        expect(episode.usesSceneNumbering, isTrue);
        expect(
          episode.markers,
          contains(CalendarMarker.sceneNumberingNotVerified),
        );
        expect(_read(records.first).sceneSeasonNumber, isNull);
        expect(_read(records.first).usesSceneNumbering, isFalse);
      });
    });
  }

  group('custom formats', () {
    test('are read by name, with the score', () {
      final raw = {
        ..._records('4.0.20.3014', 'episodefile_1').first,
        'customFormats': [
          {'id': 1, 'name': 'x265'},
          {'id': 2, 'name': 'Atmos'},
          {'id': 3, 'name': ''},
          {'id': 4},
        ],
        'customFormatScore': -15,
      };

      final file = readFile(raw);

      expect(file.customFormats, ['x265', 'Atmos']);
      expect(file.customFormatScore, -15);
    });

    test('are none when the file has no list or score', () {
      final raw = {..._records('4.0.20.3014', 'episodefile_1').first}
        ..remove('customFormats')
        ..remove('customFormatScore')
        ..remove('releaseGroup')
        ..remove('relativePath');

      final file = readFile(raw);

      expect(file.customFormats, isEmpty);
      expect(file.customFormatScore, isNull);
      expect(file.releaseGroup, isNull);
      expect(file.relativePath, isNull);
    });
  });

  group('the episodes of a series', () {
    Future<Map<int, Episode>> children(Harness harness) async => {
      for (final item in await ok(harness.library.children(seriesRef(1))))
        item.ref.remoteId: item as Episode,
    };

    test('carry the progress of their download', () async {
      final harness = Harness();
      final queued = harness.server.queue.singleWhere(
        (record) => record['episodeId'] == 14,
      );
      queued['sizeleft'] = (queued['size']! as int) ~/ 4;
      queued['status'] = 'downloading';
      queued.remove('errorMessage');

      final episodes = await children(harness);

      expect(episodes[14]!.queueProgress, closeTo(0.75, 0.001));
      expect(episodes[13]!.queueProgress, isNull);
    });

    test('carry the use of scene numbering of the series', () async {
      final harness = Harness();
      byId(harness.server.series, 1)['useSceneNumbering'] = true;
      byId(harness.server.episodes[1]!, 13)
        ..['sceneSeasonNumber'] = 3
        ..['sceneEpisodeNumber'] = 4;

      final episodes = await children(harness);

      expect(episodes[13]!.usesSceneNumbering, isTrue);
      expect(episodes[13]!.sceneSeasonNumber, 3);
      expect(episodes[13]!.sceneEpisodeNumber, 4);
    });

    test('are read with the one request that was already allowed', () async {
      final harness = Harness();

      await children(harness);

      final reads = [
        for (final request in harness.server.requests)
          if (request.path == 'api/v3/episode') request,
      ];
      expect(reads, hasLength(1));
      expect(reads.single.query['includeEpisodeFile'], ['true']);
      expect(harness.server.writes, isEmpty);
    });
  });
}
