import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/adapters/files.dart';
import 'package:lidarr/src/models/file_previews.dart';

import 'support.dart';

const _recordedArtist = 1;

const _recordedAlbum = 13;

Harness _harness({
  List<Map<String, Object?>>? renames,
  List<Map<String, Object?>>? retags,
}) {
  final harness = Harness();
  harness.server.renames = renames ?? records('rename_preview_artist');
  harness.server.retags = retags ?? records('retag_preview_artist');
  return harness;
}

Future<List<RenameItem>> _rename(Harness harness, [ItemRef? album]) =>
    ok(harness.files.renamePreview(artistRef(_recordedArtist), album: album));

Future<List<RetagItem>> _retag(Harness harness, [ItemRef? album]) =>
    ok(harness.files.retagPreview(artistRef(_recordedArtist), album: album));

void main() {
  group('the rename preview', () {
    test('reads the recorded answer of Lidarr', () async {
      final harness = _harness();

      final items = await _rename(harness);

      expect(items, hasLength(4));
      expect(items.map((item) => item.fileId), [4, 3, 2, 1]);
      expect(items.map((item) => item.trackNumbers), [
        [4],
        [3],
        [2],
        [1],
      ]);
      expect(items.every((item) => item.artistId == _recordedArtist), isTrue);
      expect(items.every((item) => item.albumId == _recordedAlbum), isTrue);
      expect(items.first.existingPath, isNotEmpty);
      expect(items.first.newPath, isNot(items.first.existingPath));
    });

    test('asks for the artist with one GET and nothing else', () async {
      final harness = _harness();

      await _rename(harness);

      final request = harness.server.requests.single;
      expect(request.method, HttpMethod.get);
      expect(request.path, 'api/v1/rename');
      expect(request.query, {
        'artistId': ['1'],
      });
    });

    test('asks for one album with the artist and the album', () async {
      final harness = _harness();

      final items = await _rename(harness, albumRef(_recordedAlbum));

      expect(items, hasLength(4));
      expect(harness.server.requests.single.query, {
        'artistId': ['1'],
        'albumId': ['13'],
      });
    });

    test('reads the recorded empty answer as nothing to rename', () async {
      final harness = _harness(renames: records('rename_preview_empty'));

      expect(await _rename(harness), isEmpty);
    });

    test('lists no file of an album that needs no rename', () async {
      final harness = _harness();

      expect(await _rename(harness, albumRef(1)), isEmpty);
    });

    test('reports an artist the server does not know', () async {
      final harness = _harness();

      final failure = await failureOf(
        harness.files.renamePreview(artistRef(99)),
      );

      expect(failure, isA<NotFound>());
    });

    for (final (name, change)
        in <(String, void Function(Map<String, Object?>))>[
          ('a file without an id', (record) => record.remove('trackFileId')),
          ('a file with an id of zero', (record) => record['trackFileId'] = 0),
          (
            'a file without its old path',
            (record) => record.remove('existingPath'),
          ),
          ('a file without its new path', (record) => record.remove('newPath')),
          ('a file without its album', (record) => record.remove('albumId')),
        ]) {
      test('refuses $name as malformed', () async {
        final copy = (jsonDecode(
          jsonEncode(records('rename_preview_artist')),
        ) as List<Object?>).cast<Map<String, Object?>>();
        change(copy.first);
        final harness = _harness(renames: copy);

        final failure = await failureOf(
          harness.files.renamePreview(artistRef(_recordedArtist)),
        );

        expect(failure, isA<MalformedResponse>());
      });
    }

    test('reports a server that is down once', () async {
      final harness = _harness();
      harness.server.goOffline();

      final failure = await failureOf(
        harness.files.renamePreview(artistRef(_recordedArtist)),
      );

      expect(failure, isA<Unreachable>());
      expect(harness.server.requests, hasLength(1));
    });

    test('is for artists and albums of this server only', () async {
      final harness = _harness();

      await expectProgrammingError(
        () => harness.files.renamePreview(albumRef(1)),
      );
      await expectProgrammingError(
        () => harness.files.renamePreview(elsewhere),
      );
      await expectProgrammingError(
        () => harness.files.renamePreview(artistRef(1), album: artistRef(2)),
      );
      expect(harness.server.requests, isEmpty);
    });
  });

  group('the retag preview', () {
    test('reads the recorded answer of Lidarr', () async {
      final harness = _harness();

      final items = await _retag(harness);

      expect(items, hasLength(4));
      expect(items.map((item) => item.fileId), [1, 2, 3, 4]);
      expect(items.every((item) => item.path.isNotEmpty), isTrue);
      expect(items.first.trackNumbers, [1]);
      expect(items.first.changes, hasLength(9));
    });

    test('keeps the old value of a tag and its new one apart', () async {
      final harness = _harness();

      final changes = (await _retag(harness)).first.changes;

      final fresh = changes.first;
      expect(fresh.field, isNotEmpty);
      expect(fresh.oldValue, isNull);
      expect(fresh.newValue, isNotNull);
      final disc = changes[1];
      expect(disc.oldValue, isNotNull);
      expect(disc.newValue, isNotNull);
      expect(disc.oldValue, isNot(disc.newValue));
    });

    test('reads an empty old value as no value', () async {
      final harness = _harness();

      final changes = (await _retag(harness)).first.changes;

      final emptied = [
        for (final raw
            in (records('retag_preview_artist').first['changes']!
                as List<Object?>))
          if ((raw! as Map<String, Object?>)['oldValue'] == '')
            (raw as Map<String, Object?>)['field'],
      ];
      expect(emptied, isNotEmpty);
      expect(
        changes
            .where((change) => emptied.contains(change.field))
            .every((change) => change.oldValue == null),
        isTrue,
      );
    });

    test('asks for the artist and an album with GET retag', () async {
      final harness = _harness();

      await _retag(harness);
      await _retag(harness, albumRef(_recordedAlbum));

      expect(harness.asked, [
        line(HttpMethod.get, 'retag'),
        line(HttpMethod.get, 'retag'),
      ]);
      expect(harness.server.requests.first.query, {
        'artistId': ['1'],
      });
      expect(harness.server.requests.last.query, {
        'artistId': ['1'],
        'albumId': ['13'],
      });
    });

    test('reads the recorded empty answer as nothing to retag', () async {
      final harness = _harness(retags: records('retag_preview_empty'));

      expect(await _retag(harness), isEmpty);
    });

    for (final (name, change)
        in <(String, void Function(Map<String, Object?>))>[
          ('a file without an id', (record) => record.remove('trackFileId')),
          ('a file without its path', (record) => record.remove('path')),
          ('a file without its changes', (record) => record.remove('changes')),
          (
            'a change without its field',
            (record) =>
                ((record['changes']! as List<Object?>).first!
                        as Map<String, Object?>)
                    .remove('field'),
          ),
        ]) {
      test('refuses $name as malformed', () async {
        final copy = jsonDecode(
          jsonEncode(records('retag_preview_artist')),
        ) as List<Object?>;
        final records_ = copy.cast<Map<String, Object?>>();
        change(records_.first);
        final harness = _harness(retags: records_);

        final failure = await failureOf(
          harness.files.retagPreview(artistRef(_recordedArtist)),
        );

        expect(failure, isA<MalformedResponse>());
      });
    }
  });

  group('running a rename or a retag', () {
    for (final (job, name, fixture) in [
      (FileJob.rename, 'RenameFiles', 'rename_command_files'),
      (FileJob.retag, 'RetagFiles', 'retag_command_files'),
    ]) {
      test('sends $name with the artist and the chosen file ids', () async {
        final harness = _harness();

        final command = await ok(
          harness.files.run(job, artistRef(_recordedArtist), [4, 2]),
        );

        expect(harness.asked, [
          if (job == FileJob.rename) line(HttpMethod.get, 'config/naming'),
          line(HttpMethod.post, 'command'),
        ]);
        final request = harness.server.writes.single;
        expect(request.method, HttpMethod.post);
        expect(request.path, 'api/v1/command');
        expect(sentBody(request), {
          'name': name,
          'artistId': 1,
          'files': [4, 2],
        });
        expect(command.id, record(fixture)['id']);
      });

      test('sends nothing for no file or for a file without an id', () async {
        final harness = _harness();

        await expectProgrammingError(
          () => harness.files.run(job, artistRef(1), const []),
        );
        await expectProgrammingError(
          () => harness.files.run(job, artistRef(1), [0]),
        );
        await expectProgrammingError(
          () => harness.files.run(job, albumRef(1), [1]),
        );
        expect(harness.server.requests, isEmpty);
      });
    }

    test(
      'reports a refusal of the server once and sends one request',
      () async {
        final harness = _harness();
        harness.server.writeAnswer = FakeLidarr.body(
          '[{"errorMessage":"No"}]',
          status: 400,
          write: true,
        );

        final failure = await failureOf(
          harness.files.run(FileJob.rename, artistRef(1), [1]),
        );

        expect(failure, isA<Validation>());
        expect(harness.server.writes, hasLength(1));
      },
    );

    test('reads an unknown outcome as unknown', () async {
      final harness = _harness();
      harness.server.writeAnswer = FakeLidarr.body(
        '',
        status: 504,
        write: true,
      );

      final failure = await failureOf(
        harness.files.run(FileJob.retag, artistRef(1), [1]),
      );

      expect(failure, isA<OutcomeUnknown>());
    });
  });
}
