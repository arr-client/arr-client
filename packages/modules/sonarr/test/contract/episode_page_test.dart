import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sonarr/src/models/episode_record.dart';
import 'package:sonarr/src/models/media_record.dart';

import 'support.dart';

const _versions = ['4.0.0.748', '4.0.20.3014', '5.0.0.3041'];

const _episodeFixtures = {
  '4.0.0.748': 'episode_5',
  '4.0.20.3014': 'episode_1',
  '5.0.0.3041': 'episode_5',
};

const _fileFixtures = {
  '4.0.0.748': 'episodefile_5',
  '4.0.20.3014': 'episodefile_1',
  '5.0.0.3041': 'episodefile_5',
};

List<Map<String, Object?>> _records(String version, String name) => (jsonDecode(
  File('test/fixtures/$version/$name.json').readAsStringSync(),
) as List<Object?>).cast<Map<String, Object?>>();

Episode _read(Map<String, Object?> record) => readEpisode(
  record,
  ref: episodeRef(record['id']! as int),
  series: seriesRef(record['seriesId']! as int),
  seriesTitle: 'S',
  state: ItemState.missing,
);

void main() {
  for (final version in _versions) {
    group('Sonarr $version', () {
      final raw = _records(version, _fileFixtures[version]!).first;
      final media = raw['mediaInfo'];

      test('a file keeps what its media info says, and only that', () {
        final file = readFile(raw);

        if (media is Map<String, Object?>) {
          expect(file.videoBitDepth, switch (media['videoBitDepth']) {
            final int depth when depth > 0 => depth,
            _ => null,
          });
          expect(file.audioLanguages, switch (media['audioLanguages']) {
            final String languages when languages.isNotEmpty => languages,
            _ => null,
          });
          expect(file.mediaRunTime, media['runTime']);
          expect(file.subtitles, isNull);
          expect(file.dynamicRange, isNull);
        } else {
          expect(file.video, isNull);
          expect(file.audio, isNull);
          expect(file.videoBitDepth, isNull);
          expect(file.dynamicRange, isNull);
          expect(file.audioLanguages, isNull);
          expect(file.subtitles, isNull);
          expect(file.mediaRunTime, isNull);
        }
      });

      test('a file keeps its scene name, its flags and its media info', () {
        final record = {
          ...raw,
          'sceneName': 'Show.S01E01.1080p.WEB-DL-GRP',
          'indexerFlags': 9,
          'mediaInfo': {
            'videoCodec': 'x265',
            'resolution': '1920x1080',
            'videoBitDepth': 10,
            'videoDynamicRangeType': 'HDR10',
            'audioCodec': 'EAC3',
            'audioChannels': 5.1,
            'audioLanguages': 'eng/jpn',
            'subtitles': 'eng/fre',
            'runTime': '0:24:10',
          },
        };

        final file = readFile(record);

        expect(file.sceneName, 'Show.S01E01.1080p.WEB-DL-GRP');
        expect(file.flags, {ReleaseFlag.freeleech, ReleaseFlag.internal});
        expect(file.video, 'x265 1920x1080');
        expect(file.videoBitDepth, 10);
        expect(file.dynamicRange, 'HDR10');
        expect(file.audio, 'EAC3 5.1');
        expect(file.audioLanguages, 'eng/jpn');
        expect(file.subtitles, 'eng/fre');
        expect(file.mediaRunTime, '0:24:10');
      });

      test('a file without those fields has none of them', () {
        final record = {...raw}
          ..remove('mediaInfo')
          ..remove('sceneName')
          ..remove('indexerFlags');

        final file = readFile(record);

        expect(file.sceneName, isNull);
        expect(file.flags, isEmpty);
        expect(file.video, isNull);
        expect(file.audio, isNull);
        expect(file.subtitles, isNull);
        expect(file.mediaRunTime, isNull);
      });

      test('the flags of the recording are read as the server wrote them', () {
        final file = readFile(raw);

        expect(file.flags, switch (raw['indexerFlags']) {
          final int bits when bits > 0 => ReleaseFlag.fromBits(bits),
          _ => isEmpty,
        });
      });

      test('an episode keeps the network of its series', () {
        final record = {
          ..._records(version, _episodeFixtures[version]!).first,
          'series': {'network': 'ABC', 'seriesType': 'standard'},
        };

        expect(_read(record).network, 'ABC');
        expect(
          _read({
            ...record,
            'series': {'network': '', 'seriesType': 'standard'},
          }).network,
          isNull,
        );
        expect(_read({...record}..remove('series')).network, isNull);
      });
    });
  }

  test('the recorded 4.0.20.3014 episode names its network', () {
    final record = _records('4.0.20.3014', 'episode_1').first;

    expect(
      _read(record).network,
      (record['series']! as Map<String, Object?>)['network'],
    );
  });

  test('the episode screen reads with the requests it already made', () async {
    final harness = Harness();

    final episode = await ok(harness.library.item(episodeRef(13)));

    final reads = [
      for (final request in harness.server.requests)
        '${request.method.name} ${request.path}',
    ];
    expect((episode as Episode).file?.mediaRunTime, '0:05');
    expect(episode.file?.videoBitDepth, 8);
    expect(episode.file?.audioLanguages, 'eng');
    expect(episode.network, isNotNull);
    expect(reads.every((read) => read.startsWith('get ')), isTrue);
    expect(harness.server.writes, isEmpty);
  });
}
