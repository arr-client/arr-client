import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/adapters/album_editor.dart';
import 'package:lidarr/src/adapters/files.dart';
import 'package:lidarr/src/api/lidarr_api.dart';

import 'support.dart';

const _version = '2.0.7.3849';

Object? _recorded(String name) =>
    jsonDecode(File('test/fixtures/$_version/$name.json').readAsStringSync());

List<Map<String, Object?>> _list(String name) =>
    (_recorded(name)! as List<Object?>).cast<Map<String, Object?>>();

class _Server extends FakeLidarr {
  _Server() {
    overrides['config/naming'] = FakeLidarr.body(
      File('test/fixtures/$_version/naming_on.json').readAsStringSync(),
    );
    overrides['system/task'] = _file('system_task');
    overrides['update'] = _file('update_list');
    overrides['log'] = _file('log_info');
    overrides['command'] = _file('command_list');
    overrides['importlist'] = _file('importlist');
    overrides['qualitydefinition'] = _file('qualitydefinition');
    overrides['trackfile'] = _file('trackfile_editor_accepted');
  }

  static Result<ServiceResponse, HttpError> _file(String name) =>
      FakeLidarr.body(
        File('test/fixtures/$_version/$name.json').readAsStringSync(),
      );

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final path = request.path.substring('api/v1/'.length);
    if (request.method == HttpMethod.get &&
        (path == 'rename' || path == 'retag')) {
      requests.add(request);
      final empty = request.query['artistId']!.single != '1';
      return _file(empty ? '${path}_preview_empty' : '${path}_preview_artist');
    }
    if (request.method == HttpMethod.post && path == 'command') {
      requests.add(request);
      final name = (sentBody(request)! as Map<String, Object?>)['name'];
      return _file(
        name == 'RenameFiles' ? 'rename_command_files' : 'retag_command_files',
      );
    }
    if (request.method == HttpMethod.put && path == 'trackfile/editor') {
      requests.add(request);
      return FakeLidarr.body(
        File('test/fixtures/$_version/trackfile_editor_accepted.json')
            .readAsStringSync(),
        status: 202,
        write: true,
      );
    }
    return super.send(request);
  }
}

void main() {
  late _Server server;
  late Harness harness;

  setUp(() {
    server = _Server();
    harness = Harness(server: server, version: _version);
  });

  group('Lidarr $_version, recorded in the third round', () {
    test('the rename preview names the files and the new paths', () async {
      final raw = _list('rename_preview_artist');

      final items = await ok(harness.files.renamePreview(artistRef(1)));

      expect(items.map((item) => item.fileId), [
        for (final record in raw) record['trackFileId'],
      ]);
      expect(items.map((item) => item.albumId), [
        for (final record in raw) record['albumId'],
      ]);
      expect(items.map((item) => item.newPath), [
        for (final record in raw) record['newPath'],
      ]);
      expect(items, isNotEmpty);
    });

    test(
      'an artist with nothing to rename or retag has empty previews',
      () async {
        expect(await ok(harness.files.renamePreview(artistRef(2))), isEmpty);
        expect(await ok(harness.files.retagPreview(artistRef(2))), isEmpty);
      },
    );

    test(
      'the retag preview names each tag with its old and new value',
      () async {
        final raw = _list('retag_preview_artist');

        final items = await ok(harness.files.retagPreview(artistRef(1)));

        expect(items.map((item) => item.fileId), [
          for (final record in raw) record['trackFileId'],
        ]);
        expect(items.first.changes, isNotEmpty);
      },
    );

    test(
      'renaming the chosen files starts the command and follows it',
      () async {
        final ids = [
          for (final record in _list('rename_preview_artist').take(2))
            record['trackFileId']! as int,
        ];

        final command = await ok(
          harness.files.run(FileJob.rename, artistRef(1), ids),
        );

        expect(command.name, 'RenameFiles');
        final body = sentBody(server.writes.last)! as Map<String, Object?>;
        expect(body['files'], ids);
        expect(body['artistId'], 1);
      },
    );

    test('retagging the chosen files starts the command', () async {
      final command = await ok(
        harness.files.run(FileJob.retag, artistRef(1), [6, 7]),
      );

      expect(command.name, 'RetagFiles');
    });

    test('renaming is allowed when Lidarr renames tracks', () async {
      expect(
        await harness.files.allowed(FileJob.rename),
        isA<Ok<void, ServiceFailure>>(),
      );
    });

    test('the server tasks, the scheduled tasks and the updates', () async {
      final reports = harness.health as SystemReports;

      final tasks = await ok(reports.tasks());
      final scheduled = await ok(reports.scheduledTasks());
      final updates = await ok(reports.updates());

      expect(tasks, hasLength(_list('command_list').length));
      expect(scheduled, hasLength(_list('system_task').length));
      expect(updates, hasLength(_list('update_list').length));
      expect(updates, isNotEmpty);
    });

    test('the events are the log of the server', () async {
      final reports = harness.health as SystemReports;
      final raw = (_recorded('log_info')! as Map)['records']! as List<Object?>;

      final page = await ok(reports.events());

      expect(page.entries, hasLength(raw.length));
    });

    test('there are no import lists on a server with none', () async {
      expect(_list('importlist'), isEmpty);
      final lists = await ok((harness.lookup as ImportLists).importLists());
      expect(lists, isEmpty);
    });

    test('a track file quality is written and the answer is read', () async {
      final editor = LidarrAlbumEditor(LidarrApi(harness.context));
      final files = await ok(harness.library.files(albumRef(2)));
      final choices = await ok(editor.qualities());
      final flac = choices.firstWhere((c) => c.quality.name == 'FLAC');

      await ok(editor.setQuality(albumRef(2), files.first, flac));

      final write = server.writes.single;
      expect(write.path, 'api/v1/trackfile/editor');
      final body = sentBody(write)! as Map<String, Object?>;
      expect(body['trackFileIds'], [files.first.id]);
      expect(((body['quality']! as Map)['quality']! as Map)['name'], 'FLAC');
    });

    test(
      'the qualities offered for a track file are the definitions',
      () async {
        final editor = LidarrAlbumEditor(LidarrApi(harness.context));

        final choices = await ok(editor.qualities());

        expect(choices.length, _list('qualitydefinition').length);
      },
    );
  });
}
