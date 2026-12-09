import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readarr/readarr_module.dart';
import 'package:readarr/src/adapters/unmapped.dart';
import 'package:readarr/src/api/readarr_api.dart';
import 'package:readarr/src/models/unmapped_record.dart';
import 'package:readarr/src/screens/unconfirmed_imports.dart';

import 'support.dart';
import 'unmapped_support.dart';

void main() {
  late Harness harness;
  late ReadarrUnmapped unmapped;

  setUp(() {
    harness = Harness(server: FakeReadarr());
    harness.server.holdUnmapped();
    unmapped = ReadarrUnmapped(ReadarrApi(harness.context));
  });

  FakeReadarr server() => harness.server;

  const match = FileMatch(
    author: MatchAuthor(id: 1, name: 'A'),
    book: MatchBook(id: 8, title: 'B'),
    edition: MatchEdition(foreignEditionId: 'e1', title: 'E', monitored: false),
  );

  for (final version in [recordedVersion, bookshelfVersion]) {
    test('reads the unmatched files recorded from $version', () async {
      server().holdUnmapped(version);

      final files = await ok(unmapped.files());

      expect(files, hasLength(records('unmapped_files', version).length));
      expect(files.first.name, endsWith('.epub'));
      expect(files.first.folder, '$booksRoot/loose');
      expect(files.first.quality, 'EPUB');
      expect(files.first.size, greaterThan(0));
      expect(files.first.block, isNull);
      expect(server().requests.first.query, {
        'unmapped': ['true'],
      });
    });

    test('Add missing is the command recorded from $version', () async {
      server().command = record('unmapped_command_add_missing', version);

      final command = await ok(unmapped.addMissing());

      expect(command.name, 'RescanFolders');
      expect(sentBody(server().writes.single), {
        'name': 'RescanFolders',
        'addNewAuthors': true,
        'filter': 'matched',
      });
    });

    test('a matched file of $version is found among the book files', () async {
      server().holdUnmapped(version);
      final file = (await ok(unmapped.files())).first;

      expect(await ok(unmapped.isMatched(file, match)), isFalse);
      server().bookFiles.add({
        ...records('unmapped_matched', version).last,
        'bookId': match.book.id,
        'path': file.path,
      });
      expect(await ok(unmapped.isMatched(file, match)), isTrue);
    });
  }

  test(
    'a match sends the listed path and quality and replaces nothing',
    () async {
      final file = (await ok(unmapped.files())).first;
      server().command = record('unmapped_command_match');

      expect((await ok(unmapped.match(file, match))).name, 'ManualImport');

      expect(sentBody(server().writes.single), {
        'name': 'ManualImport',
        'importMode': 'auto',
        'replaceExistingFiles': false,
        'files': [
          {
            'path': file.path,
            'authorId': 1,
            'bookId': 8,
            'foreignEditionId': 'e1',
            'quality': records('unmapped_files').first['quality'],
            'disableReleaseSwitching': false,
          },
        ],
      });
    },
  );

  test('a delete removes the listed file only', () async {
    final file = (await ok(unmapped.files())).first;

    await ok(unmapped.delete(file));

    expect(server().writes.single.method, HttpMethod.delete);
    expect(server().writes.single.path, 'api/v1/bookfile/${file.id}');
  });

  test('nothing is sent for a file the server no longer lists', () async {
    final file = (await ok(unmapped.files())).first;
    server().unmapped.removeWhere((record) => record['id'] == file.id);

    expect(await failureOf(unmapped.match(file, match)), isA<NotFound>());
    expect(await failureOf(unmapped.delete(file)), isA<NotFound>());
    expect(server().writes, isEmpty);
  });

  test('nothing is sent when the id now holds another path', () async {
    final file = (await ok(unmapped.files())).first;
    server().unmapped.first = {
      ...server().unmapped.first,
      'path': '$booksRoot/loose/other.epub',
    };

    expect(await failureOf(unmapped.delete(file)), isA<NotFound>());
    expect(server().writes, isEmpty);
  });

  test(
    'a file outside every root folder is neither matched nor deleted',
    () async {
      final listed = (await ok(unmapped.files())).first;
      server().unmappedRoots = [
        {...server().unmappedRoots!.single, 'path': '$booksRoot/loo'},
      ];

      final file = (await ok(unmapped.files())).first;

      expect(file.block, UnmappedBlock.outsideRootFolders);
      expect(await failureOf(unmapped.match(listed, match)), isA<Conflict>());
      expect(await failureOf(unmapped.delete(listed)), isA<Conflict>());
      expect(server().writes, isEmpty);
    },
  );

  test('a file of a Calibre library is neither matched nor deleted', () async {
    server().unmappedRoots = [
      {...server().unmappedRoots!.single, 'isCalibreLibrary': true},
    ];

    final file = (await ok(unmapped.files())).first;

    expect(file.block, UnmappedBlock.calibre);
    expect(await failureOf(unmapped.match(file, match)), isA<Conflict>());
    expect(server().writes, isEmpty);
  });

  for (final flag in [null, 'false', 0]) {
    test(
      'a root folder whose Calibre flag is $flag blocks its files',
      () async {
        server().calibreRoot(flag);

        final file = (await ok(unmapped.files())).first;

        expect(file.block, UnmappedBlock.calibre);
        expect(await failureOf(unmapped.delete(file)), isA<Conflict>());
        expect(server().writes, isEmpty);
      },
    );
  }

  for (final flag in [true, null]) {
    for (final (audio, books) in [
      ('no', 'allFiles'),
      ('no', 'sync'),
      ('allFiles', 'newFiles'),
      ('sync', 'newFiles'),
      ('unexpected', 'newFiles'),
    ]) {
      test(
        'no scan with a Calibre flag of $flag and tags $audio and $books',
        () async {
          server()
            ..calibreRoot(flag)
            ..writeTags(audio: audio, books: books);

          expect((await ok(unmapped.checkScan())).refused, isTrue);
          expect(await failureOf(unmapped.addMissing()), isA<Conflict>());
          expect(server().writes, isEmpty);
        },
      );
    }

    test('no scan with a Calibre flag of $flag and no audio setting', () async {
      server().calibreRoot(flag);
      server().metadataProvider = {...server().metadataProvider}
        ..remove('writeAudioTags');

      expect(await failureOf(unmapped.addMissing()), isA<Conflict>());
      expect(server().writes, isEmpty);
    });

    test('no scan with a Calibre flag of $flag and no settings', () async {
      server()
        ..calibreRoot(flag)
        ..overrides['config/metadataprovider'] = FakeReadarr.body(
          '',
          status: 500,
        );

      expect(await failureOf(unmapped.addMissing()), isA<Conflict>());
      expect(server().writes, isEmpty);
    });
  }

  for (final audio in ['no', 'newFiles']) {
    test('a Calibre root is scanned when tags are $audio and new', () async {
      server()
        ..calibreRoot()
        ..writeTags(audio: audio)
        ..command = record('unmapped_command_add_missing');

      await ok(unmapped.addMissing());

      expect(server().writes, hasLength(1));
    });
  }

  test('no scan when the root folders cannot be read', () async {
    server().overrides['rootfolder'] = FakeReadarr.body('', status: 500);

    expect(await failureOf(unmapped.addMissing()), isA<ServerError>());
    expect(server().writes, isEmpty);
  });

  for (final version in [recordedVersion, bookshelfVersion]) {
    test('the tag settings recorded from $version are read', () async {
      server().metadataProvider = record('config_metadataprovider', version);
      expect(await unmapped.tagScrub(), TagScrub.off);

      server().metadataProvider = record(
        'config_metadataprovider_all_files_scrub',
        version,
      );
      expect(await unmapped.tagScrub(), TagScrub.on);
    });
  }

  test('tags are removed only when existing files are written', () async {
    for (final (audio, scrub, expected) in [
      ('no', true, TagScrub.off),
      ('newFiles', true, TagScrub.off),
      ('allFiles', false, TagScrub.off),
      ('allFiles', true, TagScrub.on),
      ('sync', true, TagScrub.on),
      ('other', true, TagScrub.unknown),
    ]) {
      server().writeTags(audio: audio, scrub: scrub);
      expect(await unmapped.tagScrub(), expected, reason: '$audio $scrub');
    }
    server().metadataProvider = {'writeAudioTags': 'allFiles'};
    expect(await unmapped.tagScrub(), TagScrub.unknown);
    server().goOffline();
    expect(await unmapped.tagScrub(), TagScrub.unknown);
  });

  test('a match says when its command leaves', () async {
    final file = (await ok(unmapped.files())).first;
    server().command = record('unmapped_command_match');
    var sent = 0;

    await ok(unmapped.match(file, match, onSend: () => sent++));
    expect(sent, 1);

    server().unmapped.clear();
    await failureOf(unmapped.match(file, match, onSend: () => sent++));
    expect(sent, 1);
  });

  InstanceContext elsewhere({String? id, Uri? url}) {
    final now = harness.context.instance;
    return InstanceContext(
      instance: Instance(
        id: id ?? now.id,
        profileId: now.profileId,
        name: now.name,
        serviceType: now.serviceType,
        url: url ?? now.url,
        authKind: now.authKind,
        createdAt: now.createdAt,
        updatedAt: now.updatedAt,
      ),
      http: Harness(server: FakeReadarr()).context.http,
      artwork: harness.context.artwork,
      navigator: harness.context.navigator,
      cache: harness.context.cache,
      logger: harness.context.logger,
    );
  }

  const unsure = UnmappedFile(id: 7, path: '/books/loose/a.epub', size: 1);

  test('the lock outlives the lease of its server', () {
    final module = ReadarrModule();
    module.unconfirmedFor(harness.context).add(unsure);

    expect(module.unconfirmedFor(elsewhere()).holds(unsure), isTrue);
    expect(module.unconfirmedFor(harness.context).holds(unsure), isTrue);
  });

  test('the lock is not shared with another server', () {
    final module = ReadarrModule();
    module.unconfirmedFor(harness.context).add(unsure);

    expect(
      module.unconfirmedFor(elsewhere(id: 'other')).holds(unsure),
      isFalse,
    );
    expect(
      module
          .unconfirmedFor(elsewhere(url: Uri.parse('http://other.test')))
          .holds(unsure),
      isFalse,
    );
  });

  test('a lock tells its listeners once and lets the file go', () {
    final held = UnconfirmedImports();
    var told = 0;
    held.addListener(() => told++);

    held
      ..add(unsure)
      ..add(unsure);
    expect(told, 1);
    held
      ..remove(unsure)
      ..remove(unsure);
    expect(held.holds(unsure), isFalse);
    expect(told, 2);
  });

  test('root folders may end in a separator and use backslashes', () async {
    server().unmappedRoots = [
      {...server().unmappedRoots!.single, 'path': r'C:\Books\'},
    ];
    server().unmapped = [
      {...server().unmapped.first, 'path': r'C:\Books\loose\a.epub'},
    ];

    final file = (await ok(unmapped.files())).single;

    expect(file.block, isNull);
    expect(file.name, 'a.epub');
    expect(file.folder, r'C:\Books\loose');
  });

  test('editions put the monitored one first', () async {
    final editions = await ok(unmapped.editions(8));

    expect(editions.first.monitored, isTrue);
    expect(editions, hasLength(records('edition_book_8').length));
  });

  test('authors and books are read by name', () async {
    final authors = await ok(unmapped.authors());
    final books = await ok(unmapped.books(authors.first.id));

    expect(authors, hasLength(records('author').length));
    expect(books, isNotEmpty);
  });

  test('a read that fails is the answer', () async {
    server().goOffline();

    expect(await failureOf(unmapped.files()), isA<Unreachable>());
    expect(await failureOf(unmapped.authors()), isA<Unreachable>());
  });

  test('the library offers the way to the screen', () {
    final entry = ReadarrModule().capability<LibraryProvider>(harness.context);

    expect(
      (entry! as UnmappedFilesEntry).unmappedFilesRoute.location,
      '/instances/$instanceId/readarr/unmapped',
    );
  });
}
