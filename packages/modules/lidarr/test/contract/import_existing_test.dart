import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

class _ImportServer extends FakeLidarr {
  _ImportServer({String library = 'artist_none'}) {
    artists
      ..clear()
      ..addAll(records(library));
  }

  Map<String, Object?> filesystem = record('filesystem_unmapped');
  List<Map<String, Object?>> lists = records('importlist');
  final posted = <Map<String, Object?>>[];
  Result<ServiceResponse, HttpError>? addAnswer;
  Result<ServiceResponse, HttpError>? folderAnswer;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final path = request.path;
    if (always != null) return super.send(request);
    if (request.method == HttpMethod.get && path == 'api/v1/filesystem') {
      requests.add(request);
      return folderAnswer ?? FakeLidarr.body(jsonEncode(filesystem));
    }
    if (request.method == HttpMethod.get && path == 'api/v1/importlist') {
      requests.add(request);
      return FakeLidarr.body(jsonEncode(lists));
    }
    if (request.method == HttpMethod.get && path == 'api/v1/artist/lookup') {
      requests.add(request);
      return FakeLidarr.body(jsonEncode(_found(request.query['term']!.single)));
    }
    if (request.method == HttpMethod.post && path == 'api/v1/artist') {
      requests.add(request);
      posted.add(sentBody(request)! as Map<String, Object?>);
      return addAnswer ??
          FakeLidarr.body(
            jsonEncode(record('add_import')),
            status: 201,
            write: true,
          );
    }
    return super.send(request);
  }

  List<Map<String, Object?>> _found(String term) {
    final names = [
      for (final directory in filesystem['directories']! as List<Object?>)
        (directory! as Map<String, Object?>)['name'],
    ];
    if (term == names[2]) return records('lookup_folder');
    if (term == names[0]) return records('lookup_folder_ambiguous');
    return records('lookup_folder_none');
  }

  List<Map<String, Object?>> get directories => [
    for (final directory in filesystem['directories']! as List<Object?>)
      directory! as Map<String, Object?>,
  ];
}

class _Setup {
  _Setup({String library = 'artist_none'})
    : server = _ImportServer(library: library) {
    harness = Harness(server: server);
  }

  final _ImportServer server;
  late final Harness harness;

  ExistingImport get importer {
    final found = harness.lookup;
    expect(found, isA<ExistingImport>());
    return found as ExistingImport;
  }

  ImportLists get importLists {
    final found = harness.lookup;
    expect(found, isA<ImportLists>());
    return found as ImportLists;
  }

  String get rootPath => records('rootfolder').single['path']! as String;

  AddChoices get choices => const AddChoices(
    rootFolderId: 1,
    qualityProfileId: 1,
    metadataProfileId: 2,
    monitorOptionId: 'none',
    monitorNewItemsId: 'new',
    searchNow: false,
    tagIds: {3},
  );

  Future<AddCandidate> found(String name) async {
    final candidates = await ok(importer.lookup(name));
    return candidates.first;
  }

  Future<UnmappedFolder> folder(int index) async {
    final roots = await ok(importer.importRoots());
    return roots.single.folders.singleWhere(
      (folder) => folder.name == server.directories[index]['name'],
    );
  }
}

void main() {
  group('the folders of a root folder', () {
    test('are the folders the server lists that are not an artist', () async {
      final setup = _Setup();

      final roots = await ok(setup.importer.importRoots());

      expect(roots, hasLength(1));
      final root = roots.single;
      expect(root.id, 1);
      expect(root.path, setup.rootPath);
      expect(root.accessible, isTrue);
      expect(root.freeSpace, records('rootfolder').single['freeSpace']);
      expect(root.folders.map((folder) => folder.name).toList(), [
        for (final directory in setup.server.directories) directory['name'],
      ]);
      expect(root.folders.map((folder) => folder.path).toList(), [
        for (final directory in setup.server.directories) directory['path'],
      ]);
      expect(root.folders.map((folder) => folder.relativePath).toList(), [
        for (final directory in setup.server.directories) directory['name'],
      ]);
    });

    test('are asked for by the root folder with a closing slash', () async {
      final setup = _Setup();

      await ok(setup.importer.importRoots());

      expect(setup.harness.asked, [
        line(HttpMethod.get, 'rootfolder'),
        line(HttpMethod.get, 'artist'),
        line(HttpMethod.get, 'filesystem'),
      ]);
      final request = setup.server.requests.last;
      expect(request.query, {
        'path': ['${setup.rootPath}/'],
        'includeFiles': ['false'],
      });
    });

    test('leave out a folder that already is an artist', () async {
      final setup = _Setup(library: 'artist_one_imported');

      final root = (await ok(setup.importer.importRoots())).single;

      final taken = records('artist_one_imported').single['path'];
      expect(root.folders, hasLength(3));
      expect(root.folders.map((folder) => folder.path), isNot(contains(taken)));
    });

    test('leave out a folder whose artist path has no closing slash', () async {
      final setup = _Setup(library: 'artist_one_imported');
      final taken = records('artist_one_imported').single['path']! as String;
      setup.server.filesystem = {
        ...setup.server.filesystem,
        'directories': [
          for (final directory in setup.server.directories)
            if (directory['path'] == taken)
              {...directory, 'path': '$taken/'}
            else
              directory,
        ],
      };

      final root = (await ok(setup.importer.importRoots())).single;

      expect(root.folders, hasLength(3));
    });

    test(
      'are not looked for in a root folder the server cannot reach',
      () async {
        final setup = _Setup();
        setup.server.rootFolders.single['accessible'] = false;

        final root = (await ok(setup.importer.importRoots())).single;

        expect(root.accessible, isFalse);
        expect(root.folders, isEmpty);
        expect(
          setup.harness.asked,
          isNot(contains(line(HttpMethod.get, 'filesystem'))),
        );
      },
    );

    test('fail as the server fails', () async {
      final setup = _Setup();
      setup.server.folderAnswer = FakeLidarr.body('', status: 500);

      expect(await failureOf(setup.importer.importRoots()), isA<ServerError>());
    });

    test('are not guessed from a listing that has no folders', () async {
      final setup = _Setup();
      setup.server.folderAnswer = FakeLidarr.body('{}');

      expect(
        await failureOf(setup.importer.importRoots()),
        isA<MalformedResponse>(),
      );
    });

    test('fail when the artists cannot be read', () async {
      final setup = _Setup();
      setup.server.overrides['artist'] = FakeLidarr.body('', status: 500);

      expect(await failureOf(setup.importer.importRoots()), isA<ServerError>());
      expect(
        setup.harness.asked,
        isNot(contains(line(HttpMethod.get, 'filesystem'))),
      );
    });
  });

  group('a folder is looked up as an artist by its name', () {
    test('and a clear match is found', () async {
      final setup = _Setup();
      final folder = await setup.folder(2);

      final candidates = await ok(setup.importer.lookup(folder.name));

      expect(candidates.first.kind, MediaKind.artist);
      expect(candidates.first.title, folder.name);
      expect(candidates.first.existingRefs, isEmpty);
    });

    test('and several artists of the same name are all found', () async {
      final setup = _Setup();
      final folder = await setup.folder(0);

      final candidates = await ok(setup.importer.lookup(folder.name));

      final same = candidates.where((c) => c.title == folder.name);
      expect(same.length, greaterThan(1));
    });

    test('and no artist can be found', () async {
      final setup = _Setup();

      expect(await ok(setup.importer.lookup('Nothing like it')), isEmpty);
    });
  });

  group('adding an artist found in a folder', () {
    test(
      'posts it with the folder and the choices, and nothing moves',
      () async {
        final setup = _Setup();
        final folder = await setup.folder(2);
        final candidate = await setup.found(folder.name);
        setup.server.requests.clear();

        final added = await ok(
          setup.importer.addExisting(candidate, setup.choices, folder),
        );

        expect(added, artistRef(record('add_import')['id']! as int));
        expect(setup.harness.asked, [
          line(HttpMethod.get, 'rootfolder'),
          line(HttpMethod.get, 'artist'),
          line(HttpMethod.get, 'filesystem'),
          line(HttpMethod.get, 'rootfolder'),
          line(HttpMethod.post, 'artist'),
        ]);
        final write = setup.server.writes.single;
        expect(write.query, isEmpty);
        final body = setup.server.posted.single;
        expect(body['path'], folder.path);
        expect(body['rootFolderPath'], setup.rootPath);
        expect(body['foreignArtistId'], candidate.externalIds.musicBrainzId);
        expect(body['qualityProfileId'], 1);
        expect(body['metadataProfileId'], 2);
        expect(body['tags'], [3]);
        expect(body['monitorNewItems'], 'new');
        expect(body['monitored'], isTrue);
        expect(body['addOptions'], {
          'monitor': 'none',
          'searchForMissingAlbums': false,
        });
        expect(body, isNot(contains('moveFiles')));
        expect(body, isNot(contains('deleteFiles')));
      },
    );

    test('asks for a search only when it was chosen', () async {
      final setup = _Setup();
      final folder = await setup.folder(2);
      final candidate = await setup.found(folder.name);
      final chosen = AddChoices(
        rootFolderId: 1,
        qualityProfileId: 1,
        metadataProfileId: 1,
        monitorOptionId: 'all',
        searchNow: true,
        tagIds: const {},
      );

      await ok(setup.importer.addExisting(candidate, chosen, folder));

      expect(setup.server.posted.single['addOptions'], {
        'monitor': 'all',
        'searchForMissingAlbums': true,
      });
    });

    test('is refused for a folder the server no longer lists', () async {
      final setup = _Setup(library: 'artist_one_imported');
      final folder = await setup.folder(0);
      final taken = UnmappedFolder(
        name: folder.name,
        path: records('artist_one_imported').single['path']! as String,
        relativePath: folder.name,
      );
      final candidate = await setup.found(folder.name);

      expect(
        await failureOf(
          setup.importer.addExisting(candidate, setup.choices, taken),
        ),
        isA<Conflict>(),
      );
      expect(setup.server.writes, isEmpty);
    });

    test('is refused for a root folder the server does not have', () async {
      final setup = _Setup();
      final folder = await setup.folder(2);
      final candidate = await setup.found(folder.name);
      const other = AddChoices(
        rootFolderId: 9,
        qualityProfileId: 1,
        metadataProfileId: 1,
        monitorOptionId: 'none',
        searchNow: false,
        tagIds: {},
      );

      expect(
        await failureOf(setup.importer.addExisting(candidate, other, folder)),
        isA<Validation>(),
      );
      expect(setup.server.writes, isEmpty);
    });

    test('is refused when the artist already is in the library', () async {
      final setup = _Setup();
      final folder = await setup.folder(2);
      final candidate = await setup.found(folder.name);
      final held = Map<String, Object?>.of(
        candidate.sourceByInstance[instanceId]!,
      )..['id'] = 7;

      final answer = await failureOf(
        setup.importer.addExisting(
          AddCandidate(
            kind: MediaKind.artist,
            title: candidate.title,
            externalIds: candidate.externalIds,
            sourceByInstance: {instanceId: held},
          ),
          setup.choices,
          folder,
        ),
      );

      expect(answer, isA<Conflict>());
      expect(setup.server.writes, isEmpty);
    });

    test('is a conflict when the server says the artist exists', () async {
      final setup = _Setup();
      final folder = await setup.folder(2);
      final candidate = await setup.found(folder.name);
      setup.server.addAnswer = FakeLidarr.body(
        jsonEncode(records('add_import_exists')),
        status: 400,
        write: true,
      );

      expect(
        await failureOf(
          setup.importer.addExisting(candidate, setup.choices, folder),
        ),
        isA<Conflict>(),
      );
    });

    test('is a conflict when the server says the folder is taken', () async {
      final setup = _Setup();
      final folder = await setup.folder(2);
      final candidate = await setup.found(folder.name);
      setup.server.addAnswer = FakeLidarr.body(
        jsonEncode(records('add_import_path_taken')),
        status: 400,
        write: true,
      );

      expect(
        await failureOf(
          setup.importer.addExisting(candidate, setup.choices, folder),
        ),
        isA<Conflict>(),
      );
    });

    test('keeps what the server says for any other refusal', () async {
      final setup = _Setup();
      final folder = await setup.folder(2);
      final candidate = await setup.found(folder.name);
      setup.server.addAnswer = FakeLidarr.body(
        '[{"errorMessage":"Example"}]',
        status: 400,
        write: true,
      );

      final failure = await failureOf(
        setup.importer.addExisting(candidate, setup.choices, folder),
      );

      expect(failure, isA<Validation>());
      expect((failure as Validation).messages, ['Example']);
    });

    for (final MapEntry(:key, :value) in writeFailures.entries) {
      test('fails as $key does', () async {
        final setup = _Setup();
        final folder = await setup.folder(2);
        final candidate = await setup.found(folder.name);
        setup.server.addAnswer = value.$1;

        expect(
          (await failureOf(
            setup.importer.addExisting(candidate, setup.choices, folder),
          )).runtimeType,
          value.$2,
        );
      });
    }

    test('is not sent twice for one answer that has no id', () async {
      final setup = _Setup();
      final folder = await setup.folder(2);
      final candidate = await setup.found(folder.name);
      setup.server.addAnswer = FakeLidarr.body('{}', status: 201, write: true);

      expect(
        await failureOf(
          setup.importer.addExisting(candidate, setup.choices, folder),
        ),
        isA<OutcomeUnknown>(),
      );
      expect(setup.server.posted, hasLength(1));
    });

    test('is a programming error for an album', () async {
      final setup = _Setup();
      final folder = await setup.folder(2);
      final album = AddCandidate(
        kind: MediaKind.album,
        title: 'Album',
        externalIds: const ExternalIds(musicBrainzId: 'x'),
      );

      await expectProgrammingError(
        () => setup.importer.addExisting(album, setup.choices, folder),
      );
    });
  });

  group('import lists', () {
    test('give their name, kind and what they do', () async {
      final setup = _Setup();

      final lists = await ok(setup.importLists.importLists());

      final raw = records('importlist');
      expect(lists, hasLength(2));
      final first = lists.first;
      expect(first.id, raw[0]['id']);
      expect(first.name, raw[0]['name']);
      expect(first.implementation, raw[0]['implementationName']);
      expect(first.kind, ImportListKind.lastFm);
      expect(first.enabled, isTrue);
      expect(first.addsAutomatically, isFalse);
      expect(first.searchesForMissing, isFalse);
      expect(first.monitor?.id, 'none');
      expect(first.rootFolder, raw[0]['rootFolderPath']);
      final second = lists.last;
      expect(second.monitor?.id, 'specificAlbum');
      expect(second.searchesForMissing, isTrue);
    });

    test('name their quality profile and metadata profile', () async {
      final setup = _Setup();

      final lists = await ok(setup.importLists.importLists());

      final quality = records('qualityprofile').singleWhere(
        (profile) =>
            profile['id'] == records('importlist')[0]['qualityProfileId'],
      );
      final metadata = records('metadataprofile').singleWhere(
        (profile) =>
            profile['id'] == records('importlist')[0]['metadataProfileId'],
      );
      expect(lists.first.qualityProfile, quality['name']);
      expect(lists.first.metadataProfile, metadata['name']);
    });

    test('only read', () async {
      final setup = _Setup();

      await ok(setup.importLists.importLists());

      expect(setup.harness.asked, [
        line(HttpMethod.get, 'importlist'),
        line(HttpMethod.get, 'qualityprofile'),
        line(HttpMethod.get, 'metadataprofile'),
      ]);
      expect(setup.server.writes, isEmpty);
    });

    test('are still listed when the profiles cannot be read', () async {
      final setup = _Setup();
      setup.server.overrides['qualityprofile'] = FakeLidarr.body(
        '',
        status: 500,
      );
      setup.server.overrides['metadataprofile'] = FakeLidarr.body(
        '',
        status: 500,
      );

      final lists = await ok(setup.importLists.importLists());

      expect(lists, hasLength(2));
      expect(lists.first.qualityProfile, isNull);
      expect(lists.first.metadataProfile, isNull);
    });

    test('ask for no profile when there is no list', () async {
      final setup = _Setup();
      setup.server.lists = [];

      expect(await ok(setup.importLists.importLists()), isEmpty);
      expect(setup.harness.asked, [line(HttpMethod.get, 'importlist')]);
    });

    test('fail as the server fails', () async {
      final setup = _Setup();
      setup.server.always = FakeLidarr.body('', status: 401);

      expect(
        await failureOf(setup.importLists.importLists()),
        isA<AuthFailed>(),
      );
    });

    test('are malformed when a list has no name', () async {
      final setup = _Setup();
      setup.server.lists = [
        {...records('importlist').first}..remove('name'),
      ];

      expect(
        await failureOf(setup.importLists.importLists()),
        isA<MalformedResponse>(),
      );
    });

    test('of a kind the module does not know are unknown', () async {
      final setup = _Setup();
      setup.server.lists = [
        {...records('importlist').first, 'listType': 'somethingNew'},
      ];

      final lists = await ok(setup.importLists.importLists());

      expect(lists.single.kind, ImportListKind.unknown);
    });
  });
}
