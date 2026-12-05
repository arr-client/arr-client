import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sonarr/src/models/series_record.dart';

import 'support.dart';
import 'versions_test.dart' show VersionServer;

const _versions = ['4.0.0.748', '4.0.20.3014', '5.0.0.3041'];

List<Map<String, Object?>> _series(String version) => (jsonDecode(
  File('test/fixtures/$version/series.json').readAsStringSync(),
) as List<Object?>).cast<Map<String, Object?>>();

Series _read(Map<String, Object?> record) => readSeries(
  record,
  ItemRef(
    instanceId: 'i1',
    kind: MediaKind.series,
    remoteId: record['id']! as int,
  ),
  ItemState.downloaded,
);

void main() {
  for (final version in _versions) {
    group('Sonarr $version', () {
      test('every season keeps the counts and the size that Sonarr gives', () {
        var seasons = 0;
        for (final record in _series(version)) {
          final read = _read(record).seasons;
          final raw = (record['seasons']! as List<Object?>)
              .cast<Map<String, Object?>>();

          expect(read.map((season) => season.number), [
            for (final season in raw) season['seasonNumber'],
          ]);
          for (final (index, season) in raw.indexed) {
            final statistics = season['statistics']! as Map<String, Object?>;
            expect(read[index].monitored, season['monitored']);
            expect(read[index].episodeCount, statistics['episodeCount']);
            expect(
              read[index].episodeFileCount,
              statistics['episodeFileCount'],
            );
            expect(
              read[index].totalEpisodeCount,
              statistics['totalEpisodeCount'],
            );
            expect(read[index].sizeOnDisk, statistics['sizeOnDisk']);
            seasons++;
          }
        }
        expect(seasons, isPositive);
      });

      test('a season with files has a size and one without has none', () {
        final all = [
          for (final record in _series(version)) ..._read(record).seasons,
        ];

        expect(all.any((season) => season.sizeOnDisk > 0), isTrue);
        expect(all.any((season) => season.sizeOnDisk == 0), isTrue);
      });

      test('a season without images, as recorded, has none', () {
        for (final record in _series(version)) {
          for (final season in _read(record).seasons) {
            expect(season.images, isEmpty);
          }
        }
      });

      test('a season of a series without statistics is empty', () {
        final record = {
          ..._series(version).first,
          'seasons': [
            {'seasonNumber': 3, 'monitored': true},
          ],
        };

        final season = _read(record).seasons.single;

        expect(season.number, 3);
        expect(season.episodeCount, 0);
        expect(season.totalEpisodeCount, 0);
        expect(season.sizeOnDisk, 0);
      });

      test(
        'the history of a season asks for the series and the season',
        () async {
          final server = version == '4.0.20.3014'
              ? FakeSonarr()
              : VersionServer(version);
          final harness = Harness(server: server);

          final page = await ok(
            harness.history.history(
              target: MediaTarget(seriesRef(1), seasonNumber: 1),
            ),
          );

          final asked = server.requests.singleWhere(
            (request) => request.path == 'api/v3/history/series',
          );
          expect(asked.query['seriesId'], ['1']);
          expect(asked.query['seasonNumber'], ['1']);
          expect(page.items, isNotEmpty);
          expect(
            page.items.map((event) => event.id).toSet(),
            hasLength(page.items.length),
          );
        },
      );
    });
  }

  test('season images are read as pictures of the instance', () {
    final record = {
      ..._series('4.0.20.3014').first,
      'seasons': [
        {
          'seasonNumber': 1,
          'monitored': true,
          'images': [
            {
              'coverType': 'poster',
              'url': '/MediaCover/1/season-1.jpg',
              'remoteUrl': 'https://artworks.example.test/season-1.jpg',
            },
            {'coverType': 'poster'},
          ],
        },
      ],
    };

    final images = _read(record).seasons.single.images;

    expect(images, hasLength(1));
    expect(images.single.type, MediaImageType.poster);
    expect(images.single.remoteUrl?.host, 'artworks.example.test');
  });
}
