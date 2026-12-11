import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/models/library_record.dart';
import 'package:lidarr/src/models/media_record.dart';

List<Map<String, Object?>> _list(String version, String name) =>
    (jsonDecode(File('test/fixtures/$version/$name.json').readAsStringSync())!
            as List<Object?>)
        .cast<Map<String, Object?>>();

Map<String, Object?> _one(String version, String name) =>
    jsonDecode(File('test/fixtures/$version/$name.json').readAsStringSync())!
        as Map<String, Object?>;

void main() {
  for (final version in const ['2.0.7.3849', '3.1.6.5079']) {
    group('A manual import onto taken file names on $version', () {
      test('deleted the files it replaced and imported none', () {
        final before = {
          for (final r in _list(version, 'trackfile_import_collision_before'))
            readFile(r).id,
        };
        final after = {
          for (final r in _list(version, 'trackfile_import_collision_after'))
            readFile(r).id,
        };

        expect(before, hasLength(10));
        expect(before.difference(after), hasLength(5));
        expect(after.difference(before), isEmpty);
      });

      test('still ended as completed and successful', () {
        final command = _one(version, 'activity_import_collision_command');

        expect(command['status'], 'completed');
        expect(command['result'], 'successful');
      });

      test('leaves the tracks with the id of the file they have', () {
        final records = _list(version, 'track_import_collision_after');
        final tracks = readImportTracks(records, albumId: 2);

        expect(tracks.where((track) => track.hasFile), hasLength(5));
        for (final track in tracks) {
          final raw = records.singleWhere((r) => r['id'] == track.id);
          expect(track.fileId, track.hasFile ? raw['trackFileId'] : isNull);
        }
      });
    });
  }
}
