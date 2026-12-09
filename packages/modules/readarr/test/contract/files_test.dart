import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readarr/src/adapters/files.dart';
import 'package:readarr/src/api/readarr_api.dart';
import 'package:readarr/src/models/file_previews.dart';

import 'support.dart';

(Harness, ReadarrFiles) _files() {
  final harness = Harness()
    ..server.holdAudioBooks()
    ..server.renamePreview = records('rename_preview_author')
    ..server.retagPreview = records('retag_preview_author');
  return (harness, ReadarrFiles(ReadarrApi(harness.context)));
}

int _authorId() => records('bookfile_audio').first['authorId']! as int;

void main() {
  test('a rename preview names each file by the book of the file', () async {
    final (harness, files) = _files();
    final recorded = records('rename_preview_author');

    final items = await ok(
      files.preview(FileJob.rename, authorRef(_authorId())),
    );

    expect(items.map((item) => item.fileId), [3, 4]);
    expect(items.map((item) => item.bookTitle), [
      'Audio book 15',
      'Audio book 15',
    ]);
    final first = items.first as RenameItem;
    expect(first.existingPath, recorded.first['existingPath']);
    expect(first.newPath, recorded.first['newPath']);
    expect(harness.asked.first, line(HttpMethod.get, 'config/naming'));
    expect(harness.server.requests[1].query, {
      'authorId': ['${_authorId()}'],
    });
    expect(harness.server.writes, isEmpty);
  });

  test('a rename preview of a book asks for that book', () async {
    final (harness, files) = _files();

    await ok(
      files.preview(FileJob.rename, authorRef(_authorId()), book: bookRef(15)),
    );

    expect(harness.server.requests[1].query, {
      'authorId': ['${_authorId()}'],
      'bookId': ['15'],
    });
  });

  test('a retag preview lists every change', () async {
    final (harness, files) = _files();
    final recorded = records('retag_preview_author');

    final items = await ok(
      files.preview(FileJob.retag, authorRef(_authorId())),
    );

    expect(items.map((item) => item.bookTitle), [
      'Audio book 15',
      'Audio book 15',
      'Audio book 21',
    ]);
    final first = items.first as RetagItem;
    expect(
      first.changes,
      hasLength((recorded.first['changes']! as List<Object?>).length),
    );
    expect(first.changes[1].oldValue, isNull);
    expect(first.changes[1].newValue, '2017-11-14');
    expect(harness.server.requests.first.query, {
      'authorId': ['${_authorId()}'],
    });
  });

  test('a retag preview of a book asks by the book alone', () async {
    final (harness, files) = _files();

    await ok(
      files.preview(FileJob.retag, authorRef(_authorId()), book: bookRef(15)),
    );

    expect(harness.server.requests.first.query, {
      'bookId': ['15'],
    });
  });

  test('an empty preview asks nothing more', () async {
    final harness = Harness();
    final files = ReadarrFiles(ReadarrApi(harness.context));

    expect(await ok(files.preview(FileJob.retag, authorRef(1))), isEmpty);
    expect(harness.asked, [line(HttpMethod.get, 'retag')]);
  });

  test('a preview stands without the book names', () async {
    final (harness, files) = _files();
    harness.server.overrides['book'] = FakeReadarr.body('', status: 500);

    final items = await ok(
      files.preview(FileJob.rename, authorRef(_authorId())),
    );

    expect(items.map((item) => item.bookTitle), [null, null]);
  });

  test('a preview that cannot be read is a failure', () async {
    final (harness, files) = _files();
    harness.server.renamePreview = [
      {'bookFileId': 0},
    ];

    expect(
      await failureOf(files.preview(FileJob.rename, authorRef(_authorId()))),
      isA<MalformedResponse>(),
    );
  });

  for (final (job, name) in [
    (FileJob.rename, 'RenameFiles'),
    (FileJob.retag, 'RetagFiles'),
  ]) {
    test('$name sends the author and the files and nothing else', () async {
      final (harness, files) = _files();

      final command = await ok(files.run(job, authorRef(2), [3, 4]));

      expect(command.name, name);
      final write = harness.server.writes.single;
      expect(write.path, 'api/v1/command');
      expect(sentBody(write), {
        'name': name,
        'authorId': 2,
        'files': [3, 4],
      });
    });

    for (final MapEntry(key: failure, value: (answer, type))
        in writeFailures.entries) {
      test('$name reports $failure and is sent once', () async {
        final (harness, files) = _files();
        harness.server.writeAnswer = answer;

        expect(
          (await failureOf(files.run(job, authorRef(2), [3]))).runtimeType,
          type,
        );
        expect(harness.server.writes, hasLength(1));
      });
    }
  }

  for (final version in [recordedVersion, bookshelfVersion]) {
    test('renaming is off as $version comes', () async {
      final (harness, files) = _files();
      harness.server.naming = record('config_naming', version);

      expect(
        await failureOf(files.preview(FileJob.rename, authorRef(2))),
        isA<RenamingRefused>(),
      );
      expect(
        await failureOf(files.run(FileJob.rename, authorRef(2), [3])),
        isA<RenamingRefused>(),
      );
      expect(harness.asked.toSet(), {line(HttpMethod.get, 'config/naming')});
    });

    test('renaming turned on by $version is renamed', () async {
      final (harness, files) = _files();
      harness.server.naming = record('config_naming_renaming', version);

      await ok(files.run(FileJob.rename, authorRef(2), [3]));

      expect(harness.server.writes, hasLength(1));
    });
  }

  for (final (name, answer) in [
    ('refused', FakeReadarr.body('', status: 403)),
    ('missing', FakeReadarr.body('', status: 404)),
    ('failing', FakeReadarr.body('', status: 500)),
    ('without the setting', FakeReadarr.body('{}')),
  ]) {
    test('nothing is renamed when the naming setting is $name', () async {
      final (harness, files) = _files();
      harness.server.overrides['config/naming'] = answer;

      final preview = await failureOf(
        files.preview(FileJob.rename, authorRef(2)),
      );
      await failureOf(files.run(FileJob.rename, authorRef(2), [3]));

      expect(
        preview,
        isA<RenamingRefused>().having((f) => f.unread, 'unread', isNotNull),
      );
      expect(harness.asked.toSet(), {line(HttpMethod.get, 'config/naming')});
    });
  }

  test('a retag does not depend on the naming setting', () async {
    final (harness, files) = _files();
    harness.server.naming = record('config_naming');

    await ok(files.preview(FileJob.retag, authorRef(_authorId())));
    await ok(files.run(FileJob.retag, authorRef(2), [3]));

    expect(
      harness.asked,
      isNot(contains(line(HttpMethod.get, 'config/naming'))),
    );
  });

  for (final version in [recordedVersion, bookshelfVersion]) {
    for (final (name, scrub) in [
      ('config_metadataprovider', TagScrub.off),
      ('config_metadataprovider_scrub', TagScrub.on),
    ]) {
      test('tag scrubbing of $version is read as ${scrub.name}', () async {
        final (harness, files) = _files();
        harness.server.metadataProvider = record(name, version);

        expect(await files.tagScrub(), scrub);
        expect(harness.asked, [
          line(HttpMethod.get, 'config/metadataprovider'),
        ]);
      });
    }
  }

  for (final (name, answer) in [
    ('refused', FakeReadarr.body('', status: 403)),
    ('missing', FakeReadarr.body('', status: 404)),
    ('without the setting', FakeReadarr.body('{}')),
  ]) {
    test('tag scrubbing is unknown when its setting is $name', () async {
      final (harness, files) = _files();
      harness.server.overrides['config/metadataprovider'] = answer;

      expect(await files.tagScrub(), TagScrub.unknown);
    });
  }

  test('files outside Calibre can be retagged', () async {
    final (_, files) = _files();

    final items = await ok(
      files.preview(FileJob.retag, authorRef(_authorId())),
    );

    expect(items.map((item) => (item as RetagItem).block), [null, null, null]);
  });

  for (final (name, change, block)
      in <(String, void Function(FakeReadarr), RetagBlock)>[
        (
          'in a Calibre library',
          (server) => server.rootFolders.first['isCalibreLibrary'] = true,
          RetagBlock.calibre,
        ),
        (
          'in a Calibre library inside another folder',
          (server) => server.rootFolders.add({
            'path': '/redacted/',
            'isCalibreLibrary': true,
          }),
          RetagBlock.calibre,
        ),
        (
          'in no root folder',
          (server) => server.rootFolders.first['path'] = '/redact',
          RetagBlock.libraryUnknown,
        ),
        (
          'in a folder of unknown kind',
          (server) => server.rootFolders.first.remove('isCalibreLibrary'),
          RetagBlock.libraryUnknown,
        ),
        (
          'beside a root folder without a path',
          (server) => server.rootFolders.add({'isCalibreLibrary': true}),
          RetagBlock.libraryUnknown,
        ),
        (
          'with the root folders unread',
          (server) => server.overrides['rootfolder'] = FakeReadarr.body(
            '',
            status: 500,
          ),
          RetagBlock.libraryUnknown,
        ),
      ]) {
    test('no retag is sent for files $name', () async {
      final (harness, files) = _files();
      change(harness.server);

      final items = await ok(
        files.preview(FileJob.retag, authorRef(_authorId())),
      );
      final failure = await failureOf(
        files.run(FileJob.retag, authorRef(2), [3]),
      );

      expect(items.map((item) => (item as RetagItem).block).toSet(), {block});
      expect(failure, isA<NotReady>());
      expect(harness.server.writes, isEmpty);
    });
  }

  test('no retag is sent for a file the server does not list', () async {
    final (harness, files) = _files();

    expect(
      await failureOf(files.run(FileJob.retag, authorRef(2), [3, 999])),
      isA<NotReady>(),
    );
    expect(harness.server.writes, isEmpty);
  });

  test('no retag is sent when the files cannot be read', () async {
    final (harness, files) = _files();
    harness.server.overrides['bookfile'] = FakeReadarr.body('', status: 500);

    await failureOf(files.run(FileJob.retag, authorRef(2), [3]));

    expect(harness.server.writes, isEmpty);
  });

  test('nothing is run on no files or on another item', () async {
    final (harness, files) = _files();

    await expectProgrammingError(
      () => files.run(FileJob.rename, authorRef(2), []),
    );
    await expectProgrammingError(
      () => files.run(FileJob.rename, bookRef(15), [3]),
    );
    expect(harness.server.requests, isEmpty);
  });
}
