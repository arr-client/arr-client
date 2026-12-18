import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/adapters/album_editor.dart';
import 'package:lidarr/src/api/lidarr_api.dart';
import 'package:lidarr/src/models/quality_choice.dart';

import '../allow_list.dart';
import 'support.dart';

String _fixture(String name) =>
    File('test/fixtures/$recordedVersion/$name.json').readAsStringSync();

LidarrAlbumEditor _editor(Harness harness) =>
    LidarrAlbumEditor(LidarrApi(harness.context));

Future<Album> _album(Harness harness, int id) async =>
    (await ok(harness.library.item(albumRef(id)))) as Album;

Future<List<Track>> _tracks(Harness harness, int album) async =>
    (await ok(harness.library.children(albumRef(album)))).cast<Track>();

Future<MediaFile> _file(Harness harness) async =>
    (await _tracks(harness, 2)).firstWhere((track) => track.file != null).file!;

Future<QualityChoice> _flac(Harness harness) async =>
    (await ok(_editor(harness).qualities()))
        .singleWhere((choice) => choice.quality.name == 'FLAC');

void main() {
  group('the album facts', () {
    test('are those of the recorded album', () async {
      final harness = Harness();
      final raw = byId(harness.server.albums, 1);

      final album = await _album(harness, 1);

      expect(album.genres, raw['genres']);
      expect(album.ratings.single.value, 8.2);
      expect(album.ratings.single.votes, 21);
      expect(album.duration, const Duration(milliseconds: 3032092));
      expect(album.trackFileCount, 3);
      expect(album.totalTrackCount, 11);
      expect(album.links.map((link) => '${link.url}'), [
        for (final link in raw['links']! as List<Object?>)
          (link! as Map<String, Object?>)['url'],
      ]);
      expect(album.editions.map((edition) => edition.id), [1, 2]);
      expect(album.editions.map((edition) => edition.monitored), [true, false]);
      expect(album.editions.first.trackCount, 11);
      expect(album.switchesEditions, isTrue);
    });

    test('name every edition the server lists', () async {
      final harness = Harness();
      harness.server.overrides['album/2'] = FakeLidarr.body(
        _fixture('album_editions'),
      );

      final album = await _album(harness, 2);

      expect(album.editions, hasLength(20));
      expect(
        album.editions.where((edition) => edition.monitored).single.id,
        27,
      );
      for (final edition in album.editions) {
        expect(edition.format, isNotEmpty);
        expect(edition.countries, isNotEmpty);
        expect(edition.labels, isNotEmpty);
      }
    });

    test('are left out when the server omits them', () async {
      final harness = Harness();
      byId(harness.server.albums, 1)
        ..remove('genres')
        ..remove('ratings')
        ..remove('duration')
        ..remove('links')
        ..remove('releases')
        ..remove('disambiguation')
        ..remove('anyReleaseOk')
        ..remove('statistics');

      final album = await _album(harness, 1);

      expect(album.genres, isEmpty);
      expect(album.ratings, isEmpty);
      expect(album.duration, isNull);
      expect(album.links, isEmpty);
      expect(album.editions, isEmpty);
      expect(album.disambiguation, isNull);
      expect(album.switchesEditions, isFalse);
      expect(album.totalTrackCount, 0);
    });
  });

  group('a track file', () {
    test('says what the recorded file says', () async {
      final harness = Harness();
      harness.server.trackFiles
        ..clear()
        ..addAll(records('trackfile_hires'));

      final files = await ok(harness.library.files(albumRef(2)));
      final hires = files.last;

      expect(hires.quality!.name, 'FLAC 24bit');
      expect(hires.audioCodec, 'FLAC');
      expect(hires.audioBitRate, '266 kbps');
      expect(hires.audioSampleRate, '96kHz');
      expect(hires.audioBitDepth, '24bit');
      expect(hires.audioChannels, 1);
      expect(hires.size, 7644532);
      expect(hires.addedAt, DateTime.utc(2026, 12, 8, 1, 52, 52));
      expect(hires.qualityCutoffNotMet, isFalse);
      expect(hires.releaseGroup, isNull);
      expect(hires.sceneName, isNull);
      expect(files.first.audioBitDepth, isNull);
    });

    test('says that the cutoff is not met', () async {
      final harness = Harness();

      final file = await _file(harness);

      expect(file.qualityCutoffNotMet, isTrue);
    });

    test('counts the files below the cutoff of the recorded 3.1.6', () async {
      final harness = Harness();

      for (final (album, name) in [
        (1, 'trackfile_album_1'),
        (2, 'trackfile_album_2'),
      ]) {
        final raw = records(name);
        final files = await ok(harness.library.files(albumRef(album)));

        expect(files, hasLength(raw.length));
        expect(
          files.belowCutoff,
          raw.where((file) => file['qualityCutoffNotMet'] == true).length,
        );
        expect(files.belowCutoff, raw.length);
      }
    });

    test('counts none below when the server omits the flag', () async {
      final harness = Harness();
      for (final file in harness.server.trackFiles) {
        file.remove('qualityCutoffNotMet');
      }

      final files = await ok(harness.library.files(albumRef(2)));

      expect(files, isNotEmpty);
      expect(files.belowCutoff, 0);
    });

    test('names a release group and a scene name that are sent', () async {
      final harness = Harness();
      harness.server.trackFiles.first
        ..['releaseGroup'] = 'GRP'
        ..['sceneName'] = 'Artist-Album-GRP';

      final files = await ok(harness.library.files(albumRef(1)));

      expect(files.first.releaseGroup, 'GRP');
      expect(files.first.sceneName, 'Artist-Album-GRP');
    });
  });

  group('changing the quality', () {
    test('offers the qualities the server defines', () async {
      final harness = Harness();

      final choices = await ok(_editor(harness).qualities());

      expect(choices.map((choice) => choice.quality.id), [
        for (final definition in records('qualitydefinition'))
          (definition['quality']! as Map<String, Object?>)['id'],
      ]);
      expect(harness.asked, [line(HttpMethod.get, 'qualitydefinition')]);
    });

    test('reads the file again, then sends one change', () async {
      final harness = Harness();
      final file = await _file(harness);
      final flac = await _flac(harness);
      harness.server.requests.clear();

      await ok(_editor(harness).setQuality(albumRef(2), file, flac));

      expect(harness.asked, [
        line(HttpMethod.get, 'trackfile'),
        line(HttpMethod.put, 'trackfile/editor'),
      ]);
      expect(sentBody(harness.server.writes.single), {
        'trackFileIds': [file.id],
        'quality': {
          'quality': flac.definition,
          'revision': {'version': 1, 'real': 0, 'isRepack': false},
        },
      });
    });

    final changes = <String, void Function(Map<String, Object?> record)>{
      'moved': (record) => record['path'] = '/redacted/other.mp3',
      'of another quality': (record) => record['quality'] = {
        'quality': {'id': 4, 'name': 'MP3-320'},
      },
      'gone': (record) => record['id'] = 999999,
    };
    for (final MapEntry(:key, :value) in changes.entries) {
      test('sends nothing for a file $key since it was shown', () async {
        final harness = Harness();
        final file = await _file(harness);
        final flac = await _flac(harness);
        value(byId(harness.server.trackFiles, file.id));
        harness.server.requests.clear();

        final failure = await failureOf(
          _editor(harness).setQuality(albumRef(2), file, flac),
        );

        expect(failure, isA<Conflict>());
        expect(harness.server.writes, isEmpty);
      });
    }

    test('reports a refusal of the server', () async {
      final harness = Harness();
      final file = await _file(harness);
      final flac = await _flac(harness);
      harness.server.writeAnswer = await refusedAsRecorded(
        'trackfile_editor_refused',
      );

      expect(
        await failureOf(_editor(harness).setQuality(albumRef(2), file, flac)),
        isA<Validation>().having((f) => f.messages, 'messages', [
          'redacted-153',
        ]),
      );
    });

    test('reports a file the server no longer has as gone', () async {
      final harness = Harness();
      final file = await _file(harness);
      final flac = await _flac(harness);
      harness.server.writeAnswer = FakeLidarr.body(
        jsonEncode({
          'message': 'Expected query to return 1 rows but returned 0',
        }),
        status: 500,
        write: true,
      );

      expect(
        await failureOf(_editor(harness).setQuality(albumRef(2), file, flac)),
        isA<NotFound>(),
      );
    });

    for (final MapEntry(:key, value: (answer, type)) in writeFailures.entries) {
      test('passes on $key', () async {
        final harness = Harness();
        final file = await _file(harness);
        final flac = await _flac(harness);
        harness.server.writeAnswer = answer;

        final failure = await failureOf(
          _editor(harness).setQuality(albumRef(2), file, flac),
        );

        expect(failure.runtimeType, type);
        expect(harness.server.writes, hasLength(1));
      });
    }
  });

  group('changing the edition', () {
    test('reads the album again, then changes only the editions', () async {
      final harness = Harness();
      final before = jsonDecode(
        jsonEncode(byId(harness.server.albums, 1)),
      ) as Map<String, Object?>;

      await ok(
        _editor(harness).setEdition(
          albumRef(1),
          editionId: 2,
          currentId: 1,
          switchesEditions: false,
        ),
      );

      expect(harness.asked, [
        line(HttpMethod.get, 'command'),
        line(HttpMethod.get, 'album/1'),
        line(HttpMethod.put, 'album/1'),
      ]);
      final releases = (before['releases']! as List<Object?>)
          .cast<Map<String, Object?>>();
      expect(sentBody(harness.server.writes.single), {
        ...before,
        'anyReleaseOk': false,
        'releases': [
          {...releases[0], 'monitored': false},
          {...releases[1], 'monitored': true},
        ],
      });
    });

    test('keeps letting the server switch when asked to', () async {
      final harness = Harness();
      harness.server.overrides['album/2'] = FakeLidarr.body(
        _fixture('album_editions'),
      );
      harness.server.writeAnswer = FakeLidarr.body(
        _fixture('album_edition_accepted'),
        status: 202,
        write: true,
      );

      await ok(
        _editor(harness).setEdition(
          albumRef(2),
          editionId: 33,
          currentId: 27,
          switchesEditions: true,
        ),
      );

      final sent =
          sentBody(harness.server.writes.single)! as Map<String, Object?>;
      expect(sent['anyReleaseOk'], isTrue);
      expect(
        [
          for (final release
              in (sent['releases']! as List<Object?>)
                  .cast<Map<String, Object?>>())
            if (release['monitored'] == true) release['id'],
        ],
        [33],
      );
    });

    for (final (name, current, chosen) in [
      ('the edition in use changed', 2, 1),
      ('the chosen edition is gone', 1, 99),
    ]) {
      test('sends nothing when $name', () async {
        final harness = Harness();

        final failure = await failureOf(
          _editor(harness).setEdition(
            albumRef(1),
            editionId: chosen,
            currentId: current,
            switchesEditions: false,
          ),
        );

        expect(failure, isA<Conflict>());
        expect(harness.server.writes, isEmpty);
      });
    }

    for (final MapEntry(:key, value: (answer, type)) in writeFailures.entries) {
      test('passes on $key', () async {
        final harness = Harness()..server.writeAnswer = answer;

        final failure = await failureOf(
          _editor(harness).setEdition(
            albumRef(1),
            editionId: 2,
            currentId: 1,
            switchesEditions: false,
          ),
        );

        expect(failure.runtimeType, type);
        expect(harness.server.writes, hasLength(1));
      });
    }

    test('is only for an album of this server', () async {
      final harness = Harness();

      for (final ref in [artistRef(1), elsewhere]) {
        await expectProgrammingError(
          () => _editor(harness).setEdition(
            ref,
            editionId: 2,
            currentId: 1,
            switchesEditions: false,
          ),
        );
      }
      expect(harness.asked, isEmpty);
    });
  });

  group('the allow list', () {
    ServiceRequest put(String path, Object body) =>
        ServiceRequest(HttpMethod.put, 'api/v1/$path', body: JsonBody(body));

    const quality = {
      'quality': {'id': 6, 'name': 'FLAC'},
    };

    test('permits the quality of track files and nothing more', () {
      expect(
        allowList.permits(
          put('trackfile/editor', {
            'trackFileIds': [1],
            'quality': quality,
          }),
        ),
        isTrue,
      );
      for (final body in <Map<String, Object?>>[
        {
          'trackFileIds': [1],
        },
        {'quality': quality},
        {'trackFileIds': <int>[], 'quality': quality},
        {
          'trackFileIds': [1],
          'quality': quality,
          'path': '/music/other',
        },
        {
          'trackFileIds': [1],
          'quality': quality,
          'releaseGroup': 'GRP',
        },
      ]) {
        expect(
          allowList.permits(put('trackfile/editor', body)),
          isFalse,
          reason: '$body',
        );
      }
    });

    test('permits an album record and nothing that moves files', () {
      final album = byId(records('album_artist_1'), 1);
      expect(allowList.permits(put('album/1', album)), isTrue);
      for (final body in <Map<String, Object?>>[
        {...album}..remove('releases'),
        {...album, 'releases': <Object?>[]},
        {...album}..remove('anyReleaseOk'),
        {...album, 'path': '/music/other'},
        {...album, 'rootFolderPath': '/music/other'},
        {...album, 'moveFiles': true},
        {'id': 1, 'monitored': true},
      ]) {
        expect(
          allowList.permits(put('album/1', body)),
          isFalse,
          reason: '${body.keys}',
        );
      }
    });
  });
}
