import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/radarr_module.dart';

import 'library_support.dart';
import 'lookup_support.dart' show rejected;

const _versions = ['5.6.0.8846', '7.0.3.10918'];

Object? _read(String version, String name) => jsonDecode(
  File('test/fixtures/versions/$version/$name.json').readAsStringSync(),
);

List<Map<String, Object?>> _list(String version, String name) =>
    (_read(version, name)! as List<Object?>).cast<Map<String, Object?>>();

ServiceResponse _json(int status, Object? body) => ServiceResponse(
  statusCode: status,
  bytes: utf8.encode(jsonEncode(body)),
  headers: const {
    'content-type': ['application/json; charset=utf-8'],
  },
);

class ImportServer extends FakeRadarr {
  ImportServer(this.version) {
    roots = _list(version, 'rootfolder_unmapped');
    folderNames = [
      for (final folder in roots.single['unmappedFolders']! as List<Object?>)
        (folder! as Map<String, Object?>)['name']! as String,
    ];
  }

  final String version;
  late List<Map<String, Object?>> roots;
  late final List<String> folderNames;
  final posted = <Map<String, Object?>>[];
  Result<ServiceResponse, HttpError>? addAnswer;
  var held = false;

  List<ServiceRequest> get writes => [
    for (final request in requests)
      if (request.method != HttpMethod.get) request,
  ];

  List<Map<String, Object?>> found(String term) {
    if (term == folderNames[0]) return _list(version, 'lookup_folder');
    if (term == folderNames[1]) {
      return _list(version, 'lookup_folder_ambiguous');
    }
    return _list(version, 'lookup_folder_none');
  }

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    if (down case final answer?) return answer;
    final path = request.path;
    if (request.method == HttpMethod.get && path == 'api/v3/rootfolder') {
      return jsonAnswer(roots);
    }
    if (request.method == HttpMethod.get && path == 'api/v3/movie/lookup') {
      return jsonAnswer(found(request.query['term']!.single));
    }
    if (request.method == HttpMethod.post && path == 'api/v3/movie') {
      final body = jsonDecode(
        jsonEncode((request.body! as JsonBody).value),
      ) as Map<String, Object?>;
      posted.add(body);
      if (addAnswer case final answer?) return answer;
      if (held) return rejected(_read(version, 'add_import_exists'));
      final taken = [
        for (final folder in roots.single['unmappedFolders']! as List<Object?>)
          (folder! as Map<String, Object?>)['path'],
      ];
      if (!taken.contains(body['path'])) {
        return rejected(_read(version, 'add_import_path_taken'));
      }
      held = true;
      roots = _list(version, 'rootfolder_after_import');
      return Ok(_json(201, _read(version, 'add_import')));
    }
    return failedAnswer(const NotFound(), status: 404);
  }
}

class _Fixture {
  _Fixture(this.version) : server = ImportServer(version) {
    harness = Harness(server, version);
  }

  final String version;
  final ImportServer server;
  late final Harness harness;

  ExistingImport get import {
    final lookup = RadarrModule().capability<LookupProvider>(harness.context);
    expect(lookup, isA<ExistingImport>());
    return lookup! as ExistingImport;
  }

  Future<ImportRoot> root() async =>
      (await succeed(import.importRoots())).single;

  Future<UnmappedFolder> folder(int index) async =>
      (await root()).folders[index];

  Future<AddCandidate> candidate() async =>
      (await succeed(import.lookup(server.folderNames[0]))).single;

  AddChoices choices({
    String monitor = 'movieOnly',
    bool search = false,
    int rootFolderId = 1,
    int quality = 1,
    Set<int> tags = const {},
    MinimumAvailability? availability = MinimumAvailability.released,
  }) => AddChoices(
    rootFolderId: rootFolderId,
    qualityProfileId: quality,
    monitorOptionId: monitor,
    searchNow: search,
    tagIds: tags,
    minimumAvailability: availability,
  );
}

void main() {
  for (final version in _versions) {
    group('on Radarr $version', () {
      test('root folders report their unmapped folders', () async {
        final f = _Fixture(version);

        final root = await f.root();

        final raw = _list(version, 'rootfolder_unmapped').single;
        expect(root.id, raw['id']);
        expect(root.path, raw['path']);
        expect(root.accessible, isTrue);
        expect(root.freeSpace, raw['freeSpace']);
        final wire = raw['unmappedFolders']! as List<Object?>;
        expect(root.folders, hasLength(wire.length));
        for (var i = 0; i < wire.length; i++) {
          final folder = wire[i]! as Map<String, Object?>;
          expect(root.folders[i].name, folder['name']);
          expect(root.folders[i].path, folder['path']);
          expect(root.folders[i].relativePath, folder['relativePath']);
        }
        expect(f.server.requests.map((r) => r.path), ['api/v3/rootfolder']);
        expect(f.server.writes, isEmpty);
      });

      test('a folder is looked up by its name, as it is written', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);

        final found = await succeed(f.import.lookup(folder.name));

        expect(found.single.externalIds.tmdbId, 10378);
        expect(found.single.year, 2008);
        expect(f.server.requests.last.path, 'api/v3/movie/lookup');
        expect(f.server.requests.last.query['term'], [folder.name]);
        expect(f.server.writes, isEmpty);
      });

      test('a name shared by two movies finds both', () async {
        final f = _Fixture(version);

        final found = await succeed(f.import.lookup(f.server.folderNames[1]));

        expect(found.map((c) => c.externalIds.tmdbId), [10378, 1627969]);
        expect(found.last.year, isNull);
      });

      test('a name nothing matches finds nothing', () async {
        final f = _Fixture(version);

        final found = await succeed(f.import.lookup(f.server.folderNames[5]));

        expect(found, isEmpty);
      });

      test('adds a movie that points at the folder it was found in', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);
        final candidate = await f.candidate();
        f.server.requests.clear();

        final ref = await succeed(
          f.import.addExisting(candidate, f.choices(), folder),
        );

        expect(ref.remoteId, 1);
        expect(ref.kind, MediaKind.movie);
        final body = f.server.posted.single;
        expect(body['path'], folder.path);
        expect(body['rootFolderPath'], (await f.root()).path);
        expect(body['tmdbId'], 10378);
        expect(body['qualityProfileId'], 1);
        expect(body['monitored'], isTrue);
        expect(body['minimumAvailability'], 'released');
        expect(body['tags'], isEmpty);
        expect(body['addOptions'], {
          'monitor': 'movieOnly',
          'searchForMovie': false,
        });
        expect(body.containsKey('moveFiles'), isFalse);
        expect(body['id'], isNull);
      });

      test('reads the folders before it writes, and writes once', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);
        final candidate = await f.candidate();
        f.server.requests.clear();

        await succeed(f.import.addExisting(candidate, f.choices(), folder));

        expect(f.server.requests.map((r) => '${r.method.name} ${r.path}'), [
          'get api/v3/rootfolder',
          'post api/v3/movie',
        ]);
      });

      test('the folder leaves the unmapped list once it is a movie', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);
        final candidate = await f.candidate();
        await succeed(f.import.addExisting(candidate, f.choices(), folder));

        final after = await f.root();

        expect(after.folders.map((x) => x.path), isNot(contains(folder.path)));
        expect(after.folders, hasLength(5));
      });

      test('no monitoring is sent as unmonitored', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);
        final candidate = await f.candidate();

        await succeed(
          f.import.addExisting(candidate, f.choices(monitor: 'none'), folder),
        );

        final body = f.server.posted.single;
        expect(body['monitored'], isFalse);
        expect(body['addOptions'], containsPair('monitor', 'none'));
      });

      test('a search is sent only when the person asked for it', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);
        final candidate = await f.candidate();

        await succeed(
          f.import.addExisting(candidate, f.choices(search: true), folder),
        );

        expect(
          f.server.posted.single['addOptions'],
          containsPair('searchForMovie', true),
        );
      });

      test('the quality profile, tags and availability are sent', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);
        final candidate = await f.candidate();

        await succeed(
          f.import.addExisting(
            candidate,
            f.choices(
              quality: 3,
              tags: const {2, 5},
              availability: MinimumAvailability.inCinemas,
            ),
            folder,
          ),
        );

        final body = f.server.posted.single;
        expect(body['qualityProfileId'], 3);
        expect(body['tags'], unorderedEquals([2, 5]));
        expect(body['minimumAvailability'], 'inCinemas');
      });

      test(
        'a path the server does not list as unmapped is never sent',
        () async {
          final f = _Fixture(version);
          final candidate = await f.candidate();
          f.server.requests.clear();

          final failure = await failureOf(
            f.import.addExisting(
              candidate,
              f.choices(),
              const UnmappedFolder(
                name: 'elsewhere',
                path: '/somewhere/else/elsewhere',
                relativePath: 'elsewhere',
              ),
            ),
          );

          expect(failure, isA<Conflict>());
          expect(f.server.writes, isEmpty);
        },
      );

      test('a root folder the server does not have sends nothing', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);
        final candidate = await f.candidate();
        f.server.requests.clear();

        final failure = await failureOf(
          f.import.addExisting(candidate, f.choices(rootFolderId: 99), folder),
        );

        expect(failure, isA<Validation>());
        expect(f.server.writes, isEmpty);
      });

      test('a movie the library already has sends nothing', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);
        final held = AddCandidate(
          kind: MediaKind.movie,
          title: 'Held',
          externalIds: const ExternalIds(tmdbId: 10378),
          existingRefs: [movieRef(8)],
          sourceByInstance: {
            instanceId: {'tmdbId': 10378, 'id': 8, 'title': 'Held'},
          },
        );
        f.server.requests.clear();

        final failure = await failureOf(
          f.import.addExisting(held, f.choices(), folder),
        );

        expect(failure, isA<Conflict>());
        expect(f.server.writes, isEmpty);
      });

      test('a movie the server already has is a conflict', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);
        final candidate = await f.candidate();
        f.server.held = true;

        final failure = await failureOf(
          f.import.addExisting(candidate, f.choices(), folder),
        );

        expect(failure, isA<Conflict>());
        expect(f.server.writes, hasLength(1));
      });

      test('a folder another movie took meanwhile is a conflict', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);
        final candidate = await f.candidate();
        f.server.addAnswer = rejected(_read(version, 'add_import_path_taken'));

        final failure = await failureOf(
          f.import.addExisting(candidate, f.choices(), folder),
        );

        expect(failure, isA<Conflict>());
        expect(f.server.writes, hasLength(1));
      });

      test('any other refusal is shown as it came', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);
        final candidate = await f.candidate();
        f.server.addAnswer = rejected([
          {'errorMessage': 'Quality Profile does not exist'},
        ]);

        final failure = await failureOf(
          f.import.addExisting(candidate, f.choices(), folder),
        );

        expect(failure, isA<Validation>());
      });

      test('an answer that cannot be read is an unknown outcome', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);
        final candidate = await f.candidate();
        f.server.addAnswer = Ok(
          ServiceResponse(statusCode: 201, bytes: utf8.encode('<html>')),
        );

        final failure = await failureOf(
          f.import.addExisting(candidate, f.choices(), folder),
        );

        expect(failure, isA<OutcomeUnknown>());
        expect(f.server.writes, hasLength(1));
      });

      test('a failed write is sent once and never again', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);
        final candidate = await f.candidate();
        f.server.addAnswer = failedAnswer(const Unreachable());

        final failure = await failureOf(
          f.import.addExisting(candidate, f.choices(), folder),
        );

        expect(failure, isA<Unreachable>());
        expect(f.server.writes, hasLength(1));
      });

      test('a failure reading the folders sends nothing', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);
        final candidate = await f.candidate();
        f.server.requests.clear();
        f.server.down = failedAnswer(const Unreachable());

        final failure = await failureOf(
          f.import.addExisting(candidate, f.choices(), folder),
        );

        expect(failure, isA<Unreachable>());
        expect(f.server.writes, isEmpty);
      });

      test('a series is refused', () async {
        final f = _Fixture(version);
        final folder = await f.folder(0);

        expect(
          () => f.import.addExisting(
            const AddCandidate(
              kind: MediaKind.series,
              title: 'x',
              externalIds: ExternalIds(tvdbId: 1),
            ),
            f.choices(),
            folder,
          ),
          throwsArgumentError,
        );
      });
    });
  }
}
